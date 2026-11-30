/// Riverpod 3 Controller for Tab 1 — Extract Prompt Studio.
/// - Personal API Keys: direct private calls to Google Gemini REST API (unlimited app quota)
/// - App Free Quota (4 images/day): secure Cloudflare Worker proxy where built-in keys
///   live safely as server Secrets with silent rotation & Pacific midnight reset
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
    this.suggestionReason,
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
  final OwnKeySuggestionReason? suggestionReason;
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
    OwnKeySuggestionReason? suggestionReason,
    bool clearSuggestion = false,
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
      suggestionReason: clearSuggestion
          ? null
          : (suggestionReason ?? this.suggestionReason),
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
      clearSuggestion: true,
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
      clearSuggestion: true,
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
        clearSuggestion: true,
        lastEventId: state.lastEventId + 1,
      );
    }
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
          suggestion: null,
        ),
      GeminiErrorKind.safetyBlocked => (
          message: s.t('err_safety'),
          suggestion: null,
        ),
      _ => (
          message: usedCloudProxy
              ? s.t('err_network_cloud', <String, Object?>{
                  'reason': extractNetworkCauseHint(error, isArabic: s.isRtl),
                })
              : extractGeminiErrorMessage(error),
          suggestion: null,
        ),
    };
  }

  Future<bool> generate() async {
    final s = ref.read(appStringsProvider);
    final img = state.image;
    if (img == null) {
      state = state.copyWith(
        errorMessage: s.t('err_img_required'),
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
      ref.read(dailyQuotaProvider.notifier).refreshIfDayChanged();
      if (!cloud.isConfigured) {
        state = state.copyWith(
          errorMessage: s.t('err_cloud_not_ready'),
          suggestionReason: OwnKeySuggestionReason.serviceBusy,
          lastEventId: state.lastEventId + 1,
        );
        return false;
      }
      // Note: Do NOT block blindly on cached local quota when cloud is configured —
      // let the Cloudflare Worker + D1 verify authoritative daily quota and auto-heal
      // any local clock/cache drift.
    }

    _cancelToken?.cancel();
    final token = CancelToken();
    _cancelToken = token;

    state = state.copyWith(
      isGenerating: true,
      statusStep: s.t('optimizing_step'),
      clearError: true,
      clearInfo: true,
      clearSuggestion: true,
    );

    try {
      // Strictly guarantee <= 400 KB payload before sending to API
      final optimized = await ref.read(mediaServiceProvider).optimizeForApi(
            img,
            maxDim: 1280,
            maxBytes: maxApiImageBytes,
          );
      if (token.isCancelled || !ref.mounted) return false;

      state = state.copyWith(
        statusStep:
            s.t('analyzing_step', <String, Object?>{'model': settings.model}),
      );

      late final PromptGenerationResult result;
      if (usePersonal) {
        final personalKeys = userKeysState.orderedForExecution();
        result = await ref.read(geminiClientProvider).generatePromptFromImage(
              apiKeys: personalKeys,
              modelName: settings.model,
              optimizedBytes: optimized.bytes,
              mimeType: optimized.mime,
              origWidth: optimized.origWidth,
              origHeight: optimized.origHeight,
              mode: settings.mode,
              platform: TargetPlatformPreset.geminiApp,
              customInstructions: state.customInstructions,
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
        if (result.usedKeyIndex >= 0 &&
            result.usedKeyIndex < personalKeys.length) {
          ref
              .read(apiKeysProvider.notifier)
              .updateHealth(personalKeys[result.usedKeyIndex], ApiKeyHealth.working);
        }
        // Fire-and-forget anonymous usage count ping (no prompt/key ever sent)
        cloud.sendTelemetry(event: 'extract', usesPersonalKey: true);
      } else {
        final deviceId = await cloud.getDeviceId();
        result = await ref.read(geminiClientProvider).generatePromptViaCloud(
              proxyBaseUrl: cloud.workerBaseUrl,
              deviceId: deviceId,
              modelName: settings.model,
              optimizedBytes: optimized.bytes,
              mimeType: optimized.mime,
              origWidth: optimized.origWidth,
              origHeight: optimized.origHeight,
              mode: settings.mode,
              customInstructions: state.customInstructions,
              cancelToken: token,
            );

        if (!ref.mounted) return false;
        if (result.serverQuota != null) {
          await ref
              .read(dailyQuotaProvider.notifier)
              .syncFromServer(result.serverQuota!);
        } else {
          await ref.read(dailyQuotaProvider.notifier).consumeOne();
        }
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

      await ref.read(historyProvider.notifier).addEntry(
            prompt: result.finalPrompt,
            kind: 'extract',
            mode: settings.mode.id,
            platform: TargetPlatformPreset.geminiApp.id,
            model: result.usedModel,
            sourceImageBytes: optimized.bytes,
          );

      final chars = result.finalPrompt.length;
      final words = result.finalPrompt.trim().isEmpty
          ? 0
          : result.finalPrompt.trim().split(RegExp(r'\s+')).length;

      final doneMsg = s.t(
        settings.autoCopy
            ? 'status_prompt_ready_copied'
            : 'status_prompt_ready',
        <String, Object?>{
          'chars': s.formatNumber(chars),
          'words': s.formatNumber(words),
        },
      );

      state = state.copyWith(
        isGenerating: false,
        statusStep: '',
        prompt: result.finalPrompt,
        undoStack: nextUndo.length > 8
            ? nextUndo.sublist(nextUndo.length - 8)
            : nextUndo,
        infoMessage: doneMsg,
        clearSuggestion: true,
        lastEventId: state.lastEventId + 1,
      );
      return true;
    } on GeminiCancelledException {
      return false;
    } catch (e) {
      if (!ref.mounted) return false;
      if (e is GeminiApiException && e.serverQuota != null) {
        await ref
            .read(dailyQuotaProvider.notifier)
            .syncFromServer(e.serverQuota!);
        if (!ref.mounted) return false;
      }
      final mapped = _mapApiFailure(e, s, usedCloudProxy: !usePersonal);
      state = state.copyWith(
        isGenerating: false,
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

  Future<bool> refine(RefineAction action) async {
    final s = ref.read(appStringsProvider);
    final current = state.prompt.trim();
    if (current.isEmpty) {
      state = state.copyWith(
        errorMessage: s.t('err_no_prompt'),
        clearSuggestion: true,
        lastEventId: state.lastEventId + 1,
      );
      return false;
    }

    final settings = ref.read(appSettingsProvider);
    final userKeysState = ref.read(apiKeysProvider);
    final usePersonal = userKeysState.hasUserKeys && settings.usePersonalKeys;
    final cloud = ref.read(cloudServiceProvider);

    if (!usePersonal && !cloud.isConfigured) {
      state = state.copyWith(
        errorMessage: s.t('err_cloud_not_ready'),
        suggestionReason: OwnKeySuggestionReason.serviceBusy,
        lastEventId: state.lastEventId + 1,
      );
      return false;
    }

    _cancelToken?.cancel();
    final token = CancelToken();
    _cancelToken = token;

    state = state.copyWith(
      isRefining: true,
      statusStep: s.t('refine_working'),
      clearError: true,
      clearInfo: true,
      clearSuggestion: true,
    );

    try {
      late final RefinePromptResult res;
      if (usePersonal) {
        final personalKeys = userKeysState.orderedForExecution();
        res = await ref.read(geminiClientProvider).refinePrompt(
              apiKeys: personalKeys,
              modelName: settings.model,
              action: action,
              currentPrompt: current,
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
              },
            );
        if (!ref.mounted) return false;
        if (res.usedKeyIndex >= 0 && res.usedKeyIndex < personalKeys.length) {
          ref
              .read(apiKeysProvider.notifier)
              .updateHealth(personalKeys[res.usedKeyIndex], ApiKeyHealth.working);
        }
        cloud.sendTelemetry(event: 'refine', usesPersonalKey: true);
      } else {
        final deviceId = await cloud.getDeviceId();
        res = await ref.read(geminiClientProvider).refinePromptViaCloud(
              proxyBaseUrl: cloud.workerBaseUrl,
              deviceId: deviceId,
              modelName: settings.model,
              action: action,
              currentPrompt: current,
              cancelToken: token,
            );
        if (!ref.mounted) return false;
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
        undoStack: nextUndo.length > 8
            ? nextUndo.sublist(nextUndo.length - 8)
            : nextUndo,
        infoMessage: s.t('refine_done'),
        clearSuggestion: true,
        lastEventId: state.lastEventId + 1,
      );
      return true;
    } on GeminiCancelledException {
      return false;
    } catch (e) {
      if (!ref.mounted) return false;
      if (e is GeminiApiException && e.serverQuota != null) {
        await ref
            .read(dailyQuotaProvider.notifier)
            .syncFromServer(e.serverQuota!);
        if (!ref.mounted) return false;
      }
      final mapped = _mapApiFailure(e, s, usedCloudProxy: !usePersonal);
      state = state.copyWith(
        isRefining: false,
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

final extractStudioProvider =
    NotifierProvider<ExtractStudioNotifier, ExtractStudioState>(
  ExtractStudioNotifier.new,
);
