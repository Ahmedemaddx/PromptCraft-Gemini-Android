/// Riverpod 3 Controller for Tab 1 — Extract Prompt Studio.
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
class ExtractStudioState {
  const ExtractStudioState({
    this.image,
    this.prompt = '',
    this.undoStack = const <String>[],
    this.customInstructions = '',
    this.isGenerating = false,
    this.isRefining = false,
    this.isLoadingImage = false,
    this.statusStep = '',
    this.infoMessage,
    this.errorMessage,
    this.lastEventId = 0,
  });

  final LoadedImage? image;
  final String prompt;
  final List<String> undoStack;
  final String customInstructions;
  final bool isGenerating;
  final bool isRefining;
  final bool isLoadingImage;
  final String statusStep;
  final String? infoMessage;
  final String? errorMessage;
  final int lastEventId;

  bool get isBusy => isGenerating || isRefining;
  bool get canUndo => undoStack.isNotEmpty;

  ExtractStudioState copyWith({
    LoadedImage? image,
    bool clearImage = false,
    String? prompt,
    List<String>? undoStack,
    String? customInstructions,
    bool? isGenerating,
    bool? isRefining,
    bool? isLoadingImage,
    String? statusStep,
    String? infoMessage,
    bool clearInfo = false,
    String? errorMessage,
    bool clearError = false,
    int? lastEventId,
  }) {
    return ExtractStudioState(
      image: clearImage ? null : (image ?? this.image),
      prompt: prompt ?? this.prompt,
      undoStack: undoStack ?? this.undoStack,
      customInstructions: customInstructions ?? this.customInstructions,
      isGenerating: isGenerating ?? this.isGenerating,
      isRefining: isRefining ?? this.isRefining,
      isLoadingImage: isLoadingImage ?? this.isLoadingImage,
      statusStep: statusStep ?? this.statusStep,
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastEventId: lastEventId ?? this.lastEventId,
    );
  }
}

class ExtractStudioNotifier extends Notifier<ExtractStudioState> {
  CancelToken? _cancelToken;

  @override
  ExtractStudioState build() {
    ref.onDispose(() {
      _cancelToken?.cancel('disposed');
    });
    return const ExtractStudioState();
  }

  void setImage(LoadedImage image, {String? info}) {
    state = state.copyWith(
      image: image,
      clearError: true,
      infoMessage: info,
      lastEventId: state.lastEventId + 1,
    );
  }

  void setLoadingImage(bool loading) {
    state = state.copyWith(isLoadingImage: loading);
  }

  void clearImage() {
    state = state.copyWith(clearImage: true, clearError: true);
  }

  void setCustomInstructions(String value) {
    state = state.copyWith(customInstructions: value);
  }

  void setPromptManual(String value) {
    if (value == state.prompt) return;
    state = state.copyWith(prompt: value);
  }

  void undoPrompt() {
    if (state.undoStack.isEmpty) return;
    final nextStack = List<String>.from(state.undoStack);
    final prev = nextStack.removeLast();
    state = state.copyWith(prompt: prev, undoStack: nextStack);
  }

  void clearAll() {
    cancel();
    state = const ExtractStudioState();
  }

  void restoreFromHistory(HistoryEntry entry, LoadedImage? restoredImage) {
    state = state.copyWith(
      image: restoredImage,
      clearImage: restoredImage == null,
      prompt: entry.prompt,
      undoStack: const <String>[],
      clearError: true,
    );
    Clipboard.setData(ClipboardData(text: entry.prompt));
  }

  void cancel() {
    if (_cancelToken != null && !_cancelToken!.isCancelled) {
      _cancelToken!.cancel('User cancelled');
    }
    _cancelToken = null;
    if (state.isGenerating || state.isRefining) {
      final s = ref.read(appStringsProvider);
      state = state.copyWith(
        isGenerating: false,
        isRefining: false,
        statusStep: '',
        infoMessage: s.t('status_cancelled'),
        lastEventId: state.lastEventId + 1,
      );
    }
  }

  Future<bool> generate() async {
    final s = ref.read(appStringsProvider);
    final img = state.image;
    if (img == null) {
      state = state.copyWith(
        errorMessage: s.t('err_img_required'),
        lastEventId: state.lastEventId + 1,
      );
      return false;
    }

    final keysState = ref.read(apiKeysProvider);
    final orderedKeys = keysState.orderedForExecution();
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
      isGenerating: true,
      statusStep: s.t('optimizing_step'),
      clearError: true,
      clearInfo: true,
    );

    try {
      final optimized =
          await ref.read(mediaServiceProvider).optimizeForApi(img, maxDim: 2048);
      if (token.isCancelled || !ref.mounted) return false;

      state = state.copyWith(
        statusStep: s.t('analyzing_step', <String, Object?>{'model': settings.model}),
      );

      final result = await ref.read(geminiClientProvider).generatePromptFromImage(
            apiKeys: orderedKeys,
            modelName: settings.model,
            optimizedBytes: optimized.bytes,
            mimeType: optimized.mime,
            origWidth: optimized.origWidth,
            origHeight: optimized.origHeight,
            mode: settings.mode,
            platform: settings.platform,
            customInstructions: state.customInstructions,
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
      if (result.usedKeyIndex >= 0 && result.usedKeyIndex < orderedKeys.length) {
        ref
            .read(apiKeysProvider.notifier)
            .updateHealth(orderedKeys[result.usedKeyIndex], ApiKeyHealth.working);
      }

      final previousPrompt = state.prompt.trim();
      final nextUndo = <String>[
        ...state.undoStack,
        if (previousPrompt.isNotEmpty) previousPrompt,
      ];

      if (settings.autoCopy && result.finalPrompt.isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: result.finalPrompt));
      }
      if (settings.hapticsEnabled) {
        HapticFeedback.heavyImpact();
      }

      // Persist asynchronously into SQLite History with thumbnail
      await ref.read(historyProvider.notifier).addEntry(
            prompt: result.finalPrompt,
            kind: 'extract',
            mode: settings.mode.id,
            platform: settings.platform.id,
            model: result.usedModel,
            sourceImageBytes: img.bytes,
          );

      final chars = result.finalPrompt.length;
      final words = result.finalPrompt.trim().isEmpty
          ? 0
          : result.finalPrompt.trim().split(RegExp(r'\s+')).length;

      final doneMsg = s.t(
        settings.autoCopy ? 'status_prompt_ready_copied' : 'status_prompt_ready',
        <String, Object?>{
          'chars': s.formatNumber(chars),
          'words': s.formatNumber(words),
        },
      );

      state = state.copyWith(
        isGenerating: false,
        statusStep: '',
        prompt: result.finalPrompt,
        undoStack: nextUndo.length > 8 ? nextUndo.sublist(nextUndo.length - 8) : nextUndo,
        infoMessage: doneMsg,
        lastEventId: state.lastEventId + 1,
      );
      return true;
    } on GeminiCancelledException {
      return false;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isGenerating: false,
        statusStep: '',
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
        lastEventId: state.lastEventId + 1,
      );
      return false;
    } finally {
      if (_cancelToken == token) _cancelToken = null;
    }
  }

  Future<bool> refine(RefineAction action) async {
    final s = ref.read(appStringsProvider);
    final current = state.prompt.trim();
    if (current.isEmpty) {
      state = state.copyWith(
        errorMessage: s.t('err_no_prompt'),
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
      isRefining: true,
      statusStep: s.t('refine_working'),
      clearError: true,
      clearInfo: true,
    );

    try {
      final res = await ref.read(geminiClientProvider).refinePrompt(
            apiKeys: orderedKeys,
            modelName: settings.model,
            action: action,
            currentPrompt: current,
            cancelToken: token,
            onKeyRotated: (skippedIdx, nextIdx, reason) {
              if (skippedIdx >= 0 && skippedIdx < orderedKeys.length) {
                ref.read(apiKeysProvider.notifier).updateHealth(
                      orderedKeys[skippedIdx],
                      reason == 'quota' ? ApiKeyHealth.quota : ApiKeyHealth.invalid,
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

      final nextUndo = <String>[...state.undoStack, current];
      if (settings.autoCopy) {
        await Clipboard.setData(ClipboardData(text: res.refinedText));
      }
      if (settings.hapticsEnabled) {
        HapticFeedback.lightImpact();
      }

      state = state.copyWith(
        isRefining: false,
        statusStep: '',
        prompt: res.refinedText,
        undoStack: nextUndo.length > 8 ? nextUndo.sublist(nextUndo.length - 8) : nextUndo,
        infoMessage: s.t('refine_done'),
        lastEventId: state.lastEventId + 1,
      );
      return true;
    } on GeminiCancelledException {
      return false;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isRefining: false,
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

final extractStudioProvider =
    NotifierProvider<ExtractStudioNotifier, ExtractStudioState>(
  ExtractStudioNotifier.new,
);
