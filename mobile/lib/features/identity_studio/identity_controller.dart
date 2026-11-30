/// Riverpod 3 Controller for Tab 2 — Put Yourself in Any Photo (Identity Studio).
/// - Personal API Keys: direct private calls to Google Gemini REST API
/// - App Free Quota (4 images/day): secure Cloudflare Worker proxy with hidden server keys
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/gemini/error_classifier.dart';
import '../../core/gemini/gemini_api_client.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/media/media_service.dart';
import '../../core/network/resilient_http.dart';
import '../../core/quota/daily_quota_manager.dart';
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
    this.suggestionReason,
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
  final OwnKeySuggestionReason? suggestionReason;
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
    OwnKeySuggestionReason? suggestionReason,
    bool clearSuggestion = false,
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
      suggestionReason: clearSuggestion
          ? null
          : (suggestionReason ?? this.suggestionReason),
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
    state = state.copyWith(
      userImage: img,
      clearError: true,
      clearSuggestion: true,
    );
  }

  void setTargetImage(LoadedImage img) {
    state = state.copyWith(
      targetImage: img,
      clearError: true,
      clearSuggestion: true,
    );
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
      clearSuggestion: true,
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
    final opt = await ref.read(mediaServiceProvider).optimizeForApi(
          img,
          maxDim: 1280,
          maxBytes: maxApiImageBytes,
        );
    await ref.read(savedPortraitProvider.notifier).save(opt.bytes);
    if (!ref.mounted) return;
    final s = ref.read(appStringsProvider);
    state = state.copyWith(
      infoMessage: s.t('id_portrait_saved'),
      clearSuggestion: true,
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
        clearSuggestion: true,
        lastEventId: state.lastEventId + 1,
      );
    }
  }

  void clearAll() {
    cancel();
    state = const IdentityStudioState();
  }

  ({String message, OwnKeySuggestionReason? suggestion}) _mapApiFailure(
    Object error,
    AppStrings s, {
    required bool usedCloudProxy,
  }) {
    final kind = classifyGeminiError(error);
    return switch (kind) {
      GeminiErrorKind.appDailyLimit => (
          message: s.t('suggest_limit_title'),
          suggestion: OwnKeySuggestionReason.appDailyLimitReached,
        ),
      GeminiErrorKind.dailyQuota => (
          message: s.t('suggest_daily_title'),
          suggestion: OwnKeySuggestionReason.apiDailyQuota,
        ),
      GeminiErrorKind.rateLimit => (
          message: s.t('suggest_rate_title'),
          suggestion: OwnKeySuggestionReason.apiRateLimit,
        ),
      GeminiErrorKind.cloudNotConfigured => (
          message: s.t('err_cloud_not_ready'),
          suggestion: OwnKeySuggestionReason.serviceBusy,
        ),
      GeminiErrorKind.invalidKey => usedCloudProxy
          ? (
              message: s.t('suggest_busy_title'),
              suggestion: OwnKeySuggestionReason.serviceBusy,
            )
          : (
              message: s.t('err_personal_key_invalid'),
              suggestion: null,
            ),
      GeminiErrorKind.network => (
          message: usedCloudProxy
              ? s.t('err_network_cloud', <String, Object?>{
                  'reason': extractNetworkCauseHint(error, isArabic: s.isRtl),
                })
              : s.t('err_network'),
          suggestion: null,
        ),
      GeminiErrorKind.serverError => (
          message: s.t('err_server'),
          suggestion: usedCloudProxy ? OwnKeySuggestionReason.serviceBusy : null,
        ),
      GeminiErrorKind.safetyBlocked => (
          message: s.t('err_safety'),
          suggestion: null,
        ),
      _ => (
          message: usedCloudProxy
              ? s.t('suggest_busy_body')
              : extractGeminiErrorMessage(error),
          suggestion: usedCloudProxy ? OwnKeySuggestionReason.serviceBusy : null,
        ),
    };
  }

  Future<bool> generateFusion() async {
    final s = ref.read(appStringsProvider);
    final userImg = state.userImage;
    final targetImg = state.targetImage;

    if (userImg == null || targetImg == null) {
      state = state.copyWith(
        errorMessage: s.t('id_need_both'),
        clearSuggestion: true,
        lastEventId: state.lastEventId + 1,
      );
      return false;
    }

    final settings = ref.read(appSettingsProvider);
    final userKeysState = ref.read(apiKeysProvider);
    final usePersonal = userKeysState.hasUserKeys && settings.usePersonalKeys;
    final cloud = ref.read(cloudServiceProvider);

    if (!usePersonal) {
      final quota = ref.read(dailyQuotaProvider.notifier).refreshIfDayChanged();
      if (quota.isExhausted) {
        state = state.copyWith(
          errorMessage: s.t('suggest_limit_title'),
          suggestionReason: OwnKeySuggestionReason.appDailyLimitReached,
          lastEventId: state.lastEventId + 1,
        );
        return false;
      }
      if (!cloud.isConfigured) {
        state = state.copyWith(
          errorMessage: s.t('err_cloud_not_ready'),
          suggestionReason: OwnKeySuggestionReason.serviceBusy,
          lastEventId: state.lastEventId + 1,
        );
        return false;
      }
    }

    _cancelToken?.cancel();
    final token = CancelToken();
    _cancelToken = token;

    state = state.copyWith(
      isRunning: true,
      statusStep: s.t('optimizing_step'),
      clearError: true,
      clearInfo: true,
      clearSuggestion: true,
    );

    try {
      final media = ref.read(mediaServiceProvider);
      final optPair =
          await Future.wait<OptimizedApiImage>(<Future<OptimizedApiImage>>[
        media.optimizeForApi(userImg, maxDim: 1280, maxBytes: maxApiImageBytes),
        media.optimizeForApi(
          targetImg,
          maxDim: 1280,
          maxBytes: maxApiImageBytes,
        ),
      ]);
      if (token.isCancelled || !ref.mounted) return false;

      state = state.copyWith(
        statusStep:
            s.t('id_analyzing', <String, Object?>{'model': settings.model}),
      );

      late final IdentityFusionResult res;
      if (usePersonal) {
        final personalKeys = userKeysState.orderedForExecution();
        res = await ref.read(geminiClientProvider).generateIdentityFusionPrompt(
              apiKeys: personalKeys,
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
                if (skippedIdx >= 0 && skippedIdx < personalKeys.length) {
                  ref.read(apiKeysProvider.notifier).updateHealth(
                        personalKeys[skippedIdx],
                        reason == 'quota'
                            ? ApiKeyHealth.quota
                            : ApiKeyHealth.invalid,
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
        if (res.usedKeyIndex >= 0 && res.usedKeyIndex < personalKeys.length) {
          ref
              .read(apiKeysProvider.notifier)
              .updateHealth(personalKeys[res.usedKeyIndex], ApiKeyHealth.working);
        }
        cloud.sendTelemetry(event: 'fusion', usesPersonalKey: true);
      } else {
        final deviceId = await cloud.getDeviceId();
        res = await ref.read(geminiClientProvider).generateIdentityFusionViaCloud(
              proxyBaseUrl: cloud.workerBaseUrl,
              deviceId: deviceId,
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
            );
        if (!ref.mounted) return false;
        if (res.serverQuota != null) {
          await ref
              .read(dailyQuotaProvider.notifier)
              .syncFromServer(res.serverQuota!);
        } else {
          await ref.read(dailyQuotaProvider.notifier).consumeOne();
        }
      }

      if (settings.autoCopy && res.finalPrompt.isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: res.finalPrompt));
      }
      if (settings.hapticsEnabled) {
        HapticFeedback.heavyImpact();
      }

      await ref.read(historyProvider.notifier).addEntry(
            prompt: res.finalPrompt,
            kind: 'fusion',
            mode: state.transferMode.id,
            platform: TargetPlatformPreset.geminiApp.id,
            model: res.visionModel,
            identityNotes: res.identityLockNotes,
            sourceImageBytes: optPair[1].bytes,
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
        clearSuggestion: true,
        lastEventId: state.lastEventId + 1,
      );
      return true;
    } on GeminiCancelledException {
      return false;
    } catch (e) {
      if (!ref.mounted) return false;
      final mapped = _mapApiFailure(e, s, usedCloudProxy: !usePersonal);
      state = state.copyWith(
        isRunning: false,
        statusStep: '',
        errorMessage: mapped.message,
        suggestionReason: mapped.suggestion,
        clearSuggestion: mapped.suggestion == null,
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
