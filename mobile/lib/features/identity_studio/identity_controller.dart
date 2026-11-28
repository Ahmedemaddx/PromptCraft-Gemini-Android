/// Riverpod 3 Controller for Tab 2 — Put Yourself in Any Photo (Identity Studio).
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/gemini/gemini_api_client.dart';
import '../../core/media/media_service.dart';
import '../../core/storage/app_settings_provider.dart';
import '../../core/storage/history_database.dart';

@immutable
class IdentityStudioState {
  const IdentityStudioState({
    this.userImage,
    this.targetImage,
    this.transferMode = IdentityTransferMode.fullSceneOutfit,
    this.extraInstructions = '',
    this.finalPrompt = '',
    this.identityLockNotes = '',
    this.isRunning = false,
    this.statusStep = '',
    this.infoMessage,
    this.errorMessage,
    this.lastEventId = 0,
  });

  final LoadedImage? userImage;
  final LoadedImage? targetImage;
  final IdentityTransferMode transferMode;
  final String extraInstructions;
  final String finalPrompt;
  final String identityLockNotes;
  final bool isRunning;
  final String statusStep;
  final String? infoMessage;
  final String? errorMessage;
  final int lastEventId;

  IdentityStudioState copyWith({
    LoadedImage? userImage,
    bool clearUser = false,
    LoadedImage? targetImage,
    bool clearTarget = false,
    IdentityTransferMode? transferMode,
    String? extraInstructions,
    String? finalPrompt,
    String? identityLockNotes,
    bool? isRunning,
    String? statusStep,
    String? infoMessage,
    bool clearInfo = false,
    String? errorMessage,
    bool clearError = false,
    int? lastEventId,
  }) {
    return IdentityStudioState(
      userImage: clearUser ? null : (userImage ?? this.userImage),
      targetImage: clearTarget ? null : (targetImage ?? this.targetImage),
      transferMode: transferMode ?? this.transferMode,
      extraInstructions: extraInstructions ?? this.extraInstructions,
      finalPrompt: finalPrompt ?? this.finalPrompt,
      identityLockNotes: identityLockNotes ?? this.identityLockNotes,
      isRunning: isRunning ?? this.isRunning,
      statusStep: statusStep ?? this.statusStep,
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastEventId: lastEventId ?? this.lastEventId,
    );
  }
}

class IdentityStudioNotifier extends Notifier<IdentityStudioState> {
  CancelToken? _cancelToken;

  @override
  IdentityStudioState build() {
    ref.onDispose(() {
      _cancelToken?.cancel('disposed');
    });
    return const IdentityStudioState();
  }

  void setUserImage(LoadedImage img) {
    state = state.copyWith(userImage: img, clearError: true);
  }

  void setTargetImage(LoadedImage img) {
    state = state.copyWith(targetImage: img, clearError: true);
  }

  void clearUserImage() => state = state.copyWith(clearUser: true);
  void clearTargetImage() => state = state.copyWith(clearTarget: true);

  void swapSlots() {
    final u = state.userImage;
    final t = state.targetImage;
    state = state.copyWith(
      userImage: t,
      clearUser: t == null,
      targetImage: u,
      clearTarget: u == null,
    );
  }

  void setTransferMode(IdentityTransferMode mode) {
    state = state.copyWith(transferMode: mode);
  }

  void setExtraInstructions(String value) {
    state = state.copyWith(extraInstructions: value);
  }

  void setFinalPromptManual(String value) {
    if (value == state.finalPrompt) return;
    state = state.copyWith(finalPrompt: value);
  }

  void restoreFromHistory(HistoryEntry entry, LoadedImage? targetThumb) {
    state = state.copyWith(
      targetImage: targetThumb,
      finalPrompt: entry.prompt,
      identityLockNotes: entry.identityNotes,
      clearError: true,
    );
    Clipboard.setData(ClipboardData(text: entry.prompt));
  }

  Future<void> useSavedPortrait() async {
    final bytes = ref.read(savedPortraitProvider);
    if (bytes == null || bytes.isEmpty) return;
    final img = await ref.read(mediaServiceProvider).fromBytes(
          bytes,
          mime: 'image/jpeg',
          sourceLabel: 'Saved Portrait',
        );
    if (!ref.mounted) return;
    setUserImage(img);
  }

  Future<void> saveCurrentAsDefaultPortrait() async {
    final img = state.userImage;
    if (img == null) return;
    final opt = await ref
        .read(mediaServiceProvider)
        .optimizeForApi(img, maxDim: 1600);
    await ref.read(savedPortraitProvider.notifier).save(opt.bytes);
    if (!ref.mounted) return;
    final s = ref.read(appStringsProvider);
    state = state.copyWith(
      infoMessage: s.t('id_portrait_saved'),
      lastEventId: state.lastEventId + 1,
    );
  }

  void cancel() {
    if (_cancelToken != null && !_cancelToken!.isCancelled) {
      _cancelToken!.cancel('User cancelled');
    }
    _cancelToken = null;
    if (state.isRunning) {
      final s = ref.read(appStringsProvider);
      state = state.copyWith(
        isRunning: false,
        statusStep: '',
        infoMessage: s.t('status_cancelled'),
        lastEventId: state.lastEventId + 1,
      );
    }
  }

  void clearAll() {
    cancel();
    state = const IdentityStudioState();
  }

  Future<bool> generateFusion() async {
    final s = ref.read(appStringsProvider);
    final userImg = state.userImage;
    final targetImg = state.targetImage;

    if (userImg == null || targetImg == null) {
      state = state.copyWith(
        errorMessage: s.t('id_need_both'),
        lastEventId: state.lastEventId + 1,
      );
      return false;
    }

    final orderedKeys = ref.read(apiKeysProvider).orderedForExecution();
    if (orderedKeys.isEmpty) {
      state = state.copyWith(
        errorMessage: s.t('err_key_missing'),
        lastEventId: state.lastEventId + 1,
      );
      return false;
    }

    final settings = ref.read(appSettingsProvider);
    _cancelToken?.cancel();
    final token = CancelToken();
    _cancelToken = token;

    state = state.copyWith(
      isRunning: true,
      statusStep: s.t('optimizing_step'),
      clearError: true,
      clearInfo: true,
    );

    try {
      final media = ref.read(mediaServiceProvider);
      // Match desktop: User portrait at 2048px for max facial fidelity, target at 1600px
      final optPair = await Future.wait<OptimizedApiImage>(<Future<OptimizedApiImage>>[
        media.optimizeForApi(userImg, maxDim: 2048),
        media.optimizeForApi(targetImg, maxDim: 1600),
      ]);
      if (token.isCancelled || !ref.mounted) return false;

      state = state.copyWith(
        statusStep: s.t('id_analyzing', <String, Object?>{'model': settings.model}),
      );

      final res = await ref.read(geminiClientProvider).generateIdentityFusionPrompt(
            apiKeys: orderedKeys,
            visionModel: settings.model,
            userOptBytes: optPair[0].bytes,
            userMime: optPair[0].mime,
            targetOptBytes: optPair[1].bytes,
            targetMime: optPair[1].mime,
            targetOrigWidth: optPair[1].origWidth,
            targetOrigHeight: optPair[1].origHeight,
            transferMode: state.transferMode,
            extraInstructions: state.extraInstructions,
            cancelToken: token,
            onKeyRotated: (skippedIdx, nextIdx, reason) {
              if (skippedIdx >= 0 && skippedIdx < orderedKeys.length) {
                ref.read(apiKeysProvider.notifier).updateHealth(
                      orderedKeys[skippedIdx],
                      reason == 'quota' ? ApiKeyHealth.quota : ApiKeyHealth.invalid,
                    );
              }
              if (ref.mounted) {
                state = state.copyWith(
                  statusStep: s.t('status_key_rotated', <String, Object?>{
                    'skipped': skippedIdx + 1,
                    'new': nextIdx + 1,
                    'reason': reason,
                  }),
                );
              }
            },
            onModelFallback: (oldM, newM) {
              ref.read(appSettingsProvider.notifier).setModel(newM);
              if (ref.mounted) {
                state = state.copyWith(
                  statusStep: s.t('status_model_fallback', <String, Object?>{
                    'old': oldM,
                    'new': newM,
                  }),
                );
              }
            },
          );

      if (!ref.mounted) return false;
      if (res.usedKeyIndex >= 0 && res.usedKeyIndex < orderedKeys.length) {
        ref
            .read(apiKeysProvider.notifier)
            .updateHealth(orderedKeys[res.usedKeyIndex], ApiKeyHealth.working);
      }

      if (settings.autoCopy && res.finalPrompt.isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: res.finalPrompt));
      }
      if (settings.hapticsEnabled) {
        HapticFeedback.heavyImpact();
      }

      // Save into SQLite History as a Fusion item (using target thumbnail)
      await ref.read(historyProvider.notifier).addEntry(
            prompt: res.finalPrompt,
            kind: 'fusion',
            mode: state.transferMode.id,
            platform: TargetPlatformPreset.geminiApp.id,
            model: res.visionModel,
            identityNotes: res.identityLockNotes,
            sourceImageBytes: targetImg.bytes,
          );

      state = state.copyWith(
        isRunning: false,
        statusStep: '',
        finalPrompt: res.finalPrompt,
        identityLockNotes: res.identityLockNotes,
        infoMessage: s.t(
          settings.autoCopy ? 'id_done_copied' : 'id_done_prompt',
          <String, Object?>{'model': res.visionModel},
        ),
        lastEventId: state.lastEventId + 1,
      );
      return true;
    } on GeminiCancelledException {
      return false;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isRunning: false,
        statusStep: '',
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
        lastEventId: state.lastEventId + 1,
      );
      return false;
    } finally {
      if (_cancelToken == token) _cancelToken = null;
    }
  }
}

final identityStudioProvider =
    NotifierProvider<IdentityStudioNotifier, IdentityStudioState>(
  IdentityStudioNotifier.new,
);
