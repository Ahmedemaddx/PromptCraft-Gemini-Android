/// Direct Google Gemini REST API (v1beta) Client for Personal API Keys +
/// Secure Cloudflare Worker Cloud Proxy Mode for App Free Quota (4 images/day).
///
/// - Personal API keys ALWAYS connect directly to `generativelanguage.googleapis.com`
///   via `x-goog-api-key` header (never touching Cloudflare).
/// - Free App Quota requests connect to Cloudflare Worker where the built-in keys
///   live safely as server Secrets with silent auto-rotation and Pacific daily limits.
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../cloud/cloud_service.dart';
import '../constants/app_constants.dart';
import '../network/resilient_http.dart';
import '../prompt_engine/prompt_engine.dart';
import 'error_classifier.dart';

typedef KeyRotatedCallback = void Function(
  int skippedIdx,
  int nextIdx,
  String reason,
);
typedef ModelFallbackCallback = void Function(String oldModel, String newModel);

class PromptGenerationResult {
  const PromptGenerationResult({
    required this.rawText,
    required this.finalPrompt,
    required this.usedKeyIndex,
    required this.usedModel,
    required this.origWidth,
    required this.origHeight,
    this.serverQuota,
  });

  final String rawText;
  final String finalPrompt;
  final int usedKeyIndex;
  final String usedModel;
  final int origWidth;
  final int origHeight;
  final CloudQuotaSnapshot? serverQuota;
}

class IdentityFusionResult {
  const IdentityFusionResult({
    required this.finalPrompt,
    required this.identityLockNotes,
    required this.usedKeyIndex,
    required this.visionModel,
    this.serverQuota,
  });

  final String finalPrompt;
  final String identityLockNotes;
  final int usedKeyIndex;
  final String visionModel;
  final CloudQuotaSnapshot? serverQuota;
}

class RefinePromptResult {
  const RefinePromptResult({
    required this.refinedText,
    required this.usedKeyIndex,
    required this.usedModel,
    this.serverQuota,
  });

  final String refinedText;
  final int usedKeyIndex;
  final String usedModel;
  final CloudQuotaSnapshot? serverQuota;
}

class KeyTestResult {
  const KeyTestResult({
    required this.health,
    required this.latencyMs,
    required this.message,
  });

  final ApiKeyHealth health;
  final int latencyMs;
  final String message;
}

class GeminiCancelledException implements Exception {
  const GeminiCancelledException();
  @override
  String toString() => 'Cancelled';
}

class GeminiApiClient {
  GeminiApiClient({Dio? dio})
      : _dio = dio ??
            createResilientDio(
              baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
              connectTimeout: const Duration(seconds: 22),
              receiveTimeout: const Duration(seconds: 70),
              sendTimeout: const Duration(seconds: 50),
              headers: const <String, Object>{
                'Content-Type': 'application/json',
              },
            );

  final Dio _dio;

  static const List<Map<String, String>> _permissiveSafetySettings =
      <Map<String, String>>[
    <String, String>{
      'category': 'HARM_CATEGORY_HARASSMENT',
      'threshold': 'BLOCK_NONE',
    },
    <String, String>{
      'category': 'HARM_CATEGORY_HATE_SPEECH',
      'threshold': 'BLOCK_NONE',
    },
    <String, String>{
      'category': 'HARM_CATEGORY_SEXUALLY_EXPLICIT',
      'threshold': 'BLOCK_NONE',
    },
    <String, String>{
      'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
      'threshold': 'BLOCK_NONE',
    },
  ];

  static const Map<String, Object> _promptResultSchema = <String, Object>{
    'type': 'OBJECT',
    'properties': <String, Object>{
      'person_count': <String, Object>{'type': 'INTEGER'},
      'prompt_body': <String, Object>{'type': 'STRING'},
    },
    'required': <String>['person_count', 'prompt_body'],
  };

  static const Map<String, Object> _identitySwapSchema = <String, Object>{
    'type': 'OBJECT',
    'properties': <String, Object>{
      'identity_lock_notes': <String, Object>{'type': 'STRING'},
      'final_prompt': <String, Object>{'type': 'STRING'},
    },
    'required': <String>['identity_lock_notes', 'final_prompt'],
  };

  String? _nextFallbackModel(String currentModel, Set<String> tried) {
    for (final candidate in modelFallbackChain) {
      if (candidate != currentModel && !tried.contains(candidate)) {
        return candidate;
      }
    }
    return null;
  }

  /// Extracts text from Gemini REST JSON while ignoring thinking (`thought: true`) parts.
  ({String? text, String error}) _extractResponseText(Map<String, dynamic> body) {
    var finishReason = 'UNKNOWN';
    var blockReason = 'NOT_BLOCKED';

    final candidates = body['candidates'];
    if (candidates is List<dynamic> && candidates.isNotEmpty) {
      final first = candidates.first;
      if (first is Map<String, dynamic>) {
        finishReason = first['finishReason']?.toString() ?? 'UNKNOWN';
        final content = first['content'];
        if (content is Map<String, dynamic>) {
          final parts = content['parts'];
          if (parts is List<dynamic>) {
            final buf = StringBuffer();
            for (final part in parts) {
              if (part is Map<String, dynamic>) {
                if (part['thought'] == true) continue;
                final text = part['text']?.toString();
                if (text != null) buf.write(text);
              }
            }
            final joined = buf.toString().trim();
            if (joined.isNotEmpty) {
              return (text: joined, error: '');
            }
          }
        }
      }
    }

    final feedback = body['promptFeedback'];
    if (feedback is Map<String, dynamic> && feedback['blockReason'] != null) {
      blockReason = feedback['blockReason'].toString();
    }

    return (
      text: null,
      error: 'The model returned an empty response. '
          'Finish Reason: $finishReason · Block Reason: $blockReason',
    );
  }

  Future<Map<String, dynamic>> _postGenerateContent({
    required String apiKey,
    required String model,
    required Map<String, Object?> payload,
    CancelToken? cancelToken,
    Duration timeout = const Duration(seconds: 45),
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/models/$model:generateContent',
      data: payload,
      cancelToken: cancelToken,
      options: Options(
        receiveTimeout: timeout,
        sendTimeout: timeout,
        headers: <String, Object>{
          'x-goog-api-key': apiKey.trim(),
        },
      ),
    );
    return resp.data ?? <String, dynamic>{};
  }

  /// Calls the Cloudflare Worker proxy (`POST /v1/gemini/generate`) cleanly,
  /// returning the Gemini JSON response, actual model used, and synced quota snapshot.
  Future<({Map<String, dynamic> data, String usedModel, CloudQuotaSnapshot? quota})>
      _postViaCloudProxy({
    required String proxyBaseUrl,
    required String deviceId,
    required String model,
    required String action,
    required Map<String, Object?> payload,
    CancelToken? cancelToken,
  }) async {
    final cleanBase = proxyBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (!cleanBase.startsWith('http://') && !cleanBase.startsWith('https://')) {
      throw const GeminiApiException(
        kind: GeminiErrorKind.cloudNotConfigured,
        technicalDetail: 'Cloudflare Worker URL is not configured.',
        usedBuiltInKeys: true,
      );
    }

    try {
      final res = await resilientCloudJsonRequest(
        dio: _dio,
        method: 'POST',
        url: '$cleanBase/v1/gemini/generate',
        headers: <String, String>{
          'X-Device-Id': deviceId,
          'X-App-Version': appVersion,
          'X-Build-Number': '$appBuildNumber',
        },
        jsonBody: <String, Object?>{
          'device_id': deviceId,
          'model': model,
          'action': action,
          'payload': payload,
        },
        receiveTimeout: const Duration(seconds: 70),
        sendTimeout: const Duration(seconds: 50),
        cancelToken: cancelToken,
      );

      if (!res.isOk) {
        final respBody = res.data;
        if (respBody != null) {
          final errKind = respBody['error_kind']?.toString() ?? '';
          final msg =
              respBody['message']?.toString() ?? 'HTTP ${res.statusCode}';
          final quotaSnap = CloudQuotaSnapshot.tryParse(respBody['quota']);
          if (errKind == 'invalid_argument') {
            final reqOpts = RequestOptions(
              path: '$cleanBase/v1/gemini/generate',
            );
            throw DioException(
              requestOptions: reqOpts,
              response: Response<Map<String, dynamic>>(
                requestOptions: reqOpts,
                statusCode: res.statusCode,
                data: respBody,
              ),
              type: DioExceptionType.badResponse,
              message: msg,
            );
          }
          final mappedKind = switch (errKind) {
            'app_daily_limit' => GeminiErrorKind.appDailyLimit,
            'api_daily_quota' => GeminiErrorKind.dailyQuota,
            'api_rate_limit' => GeminiErrorKind.rateLimit,
            'model_not_found' => GeminiErrorKind.modelUnavailable,
            'service_unavailable' => GeminiErrorKind.serverError,
            'server_error' => GeminiErrorKind.serverError,
            _ => res.statusCode == 429
                ? GeminiErrorKind.rateLimit
                : (res.statusCode == 403
                    ? GeminiErrorKind.network
                    : GeminiErrorKind.serverError),
          };
          throw GeminiApiException(
            kind: mappedKind,
            technicalDetail: msg,
            usedBuiltInKeys: true,
            serverQuota: quotaSnap,
          );
        }
        // Non-JSON error body (e.g. carrier firewall / Cloudflare edge 403 / captive portal)
        final nonJsonKind = res.statusCode == 429
            ? GeminiErrorKind.rateLimit
            : (res.statusCode == 403 || res.statusCode == 0
                ? GeminiErrorKind.network
                : GeminiErrorKind.serverError);
        throw GeminiApiException(
          kind: nonJsonKind,
          technicalDetail: 'HTTP ${res.statusCode}: ${res.rawBody}',
          usedBuiltInKeys: true,
        );
      }

      final body = res.data;
      if (body == null) {
        throw GeminiApiException(
          kind: GeminiErrorKind.network,
          technicalDetail: 'Non-JSON captive portal response (HTTP ${res.statusCode})',
          usedBuiltInKeys: true,
        );
      }
      final geminiData = body['data'];
      if (geminiData is! Map<String, dynamic>) {
        throw const GeminiApiException(
          kind: GeminiErrorKind.serverError,
          technicalDetail: 'Invalid cloud proxy response.',
          usedBuiltInKeys: true,
        );
      }

      return (
        data: geminiData,
        usedModel: body['used_model']?.toString() ?? model,
        quota: CloudQuotaSnapshot.tryParse(body['quota']),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        throw const GeminiCancelledException();
      }
      if (e.response?.data is Map<String, dynamic> &&
          (e.response!.data as Map<String, dynamic>)['error_kind'] ==
              'invalid_argument') {
        rethrow;
      }
      throw GeminiApiException(
        kind: classifyGeminiError(e),
        technicalDetail: extractGeminiErrorMessage(e),
        usedBuiltInKeys: true,
      );
    }
  }

  GeminiApiException _buildTypedException(
    Object error, {
    required bool silentBuiltInMode,
    required int keyIdx,
    required String model,
  }) {
    final kind = classifyGeminiError(error);
    final raw = extractGeminiErrorMessage(error);
    if (silentBuiltInMode) {
      return GeminiApiException(
        kind: kind,
        technicalDetail: raw,
        usedBuiltInKeys: true,
      );
    }
    final detail = switch (kind) {
      GeminiErrorKind.dailyQuota =>
        'API key #${keyIdx + 1} daily quota exhausted ($model).\n$raw',
      GeminiErrorKind.rateLimit =>
        'API key #${keyIdx + 1} rate limit / too many requests ($model).\n$raw',
      GeminiErrorKind.invalidKey =>
        'API key #${keyIdx + 1} is invalid or unauthorized.\n$raw',
      _ => 'Error (Key #${keyIdx + 1} | Model: $model):\n$raw',
    };
    return GeminiApiException(
      kind: kind,
      technicalDetail: detail,
      usedBuiltInKeys: false,
    );
  }

  // ===================== Tab 1: Extract Prompt (Cloudflare Proxy Mode) =====================

  Future<PromptGenerationResult> generatePromptViaCloud({
    required String proxyBaseUrl,
    required String deviceId,
    required String modelName,
    required Uint8List optimizedBytes,
    required String mimeType,
    required int origWidth,
    required int origHeight,
    required PromptMode mode,
    String customInstructions = '',
    CancelToken? cancelToken,
  }) async {
    final b64 = await Isolate.run(() => base64Encode(optimizedBytes));
    if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();

    final built = buildSystemInstruction(
      mode: mode,
      customInstructions: customInstructions,
      imgWidth: origWidth,
      imgHeight: origHeight,
    );

    final currentModel =
        modelName.replaceFirst('models/', '').trim().isEmpty
            ? defaultModel
            : modelName.replaceFirst('models/', '').trim();

    final payloadWithSchema = <String, Object?>{
      'systemInstruction': <String, Object>{
        'parts': <Map<String, String>>[
          <String, String>{'text': built.systemPrompt},
        ],
      },
      'contents': <Map<String, Object>>[
        <String, Object>{
          'role': 'user',
          'parts': <Map<String, Object>>[
            const <String, Object>{
              'text':
                  'Analyze the attached image carefully and return the requested JSON object.',
            },
            <String, Object>{
              'inlineData': <String, String>{
                'mimeType': mimeType,
                'data': b64,
              },
            },
          ],
        },
      ],
      'generationConfig': <String, Object>{
        'temperature': built.temperature,
        'topP': 0.95,
        'maxOutputTokens': 8192,
        'responseMimeType': 'application/json',
        'responseSchema': _promptResultSchema,
      },
      'safetySettings': _permissiveSafetySettings,
    };

    ({Map<String, dynamic> data, String usedModel, CloudQuotaSnapshot? quota}) res;
    try {
      res = await _postViaCloudProxy(
        proxyBaseUrl: proxyBaseUrl,
        deviceId: deviceId,
        model: currentModel,
        action: 'extract',
        payload: payloadWithSchema,
        cancelToken: cancelToken,
      );
    } on DioException catch (schemaErr) {
      if (CancelToken.isCancel(schemaErr)) {
        throw const GeminiCancelledException();
      }
      final payloadPlain = <String, Object?>{
        ...payloadWithSchema,
        'generationConfig': <String, Object>{
          'temperature': built.temperature,
          'topP': 0.95,
          'maxOutputTokens': 8192,
          'responseMimeType': 'application/json',
        },
      };
      res = await _postViaCloudProxy(
        proxyBaseUrl: proxyBaseUrl,
        deviceId: deviceId,
        model: currentModel,
        action: 'extract',
        payload: payloadPlain,
        cancelToken: cancelToken,
      );
    }

    if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();
    final extracted = _extractResponseText(res.data);
    if (extracted.text == null) {
      throw GeminiApiException(
        kind: GeminiErrorKind.safetyBlocked,
        technicalDetail: extracted.error,
        usedBuiltInKeys: true,
      );
    }

    final finalPrompt = postprocessGeneration(
      rawText: extracted.text!,
      mode: mode,
      imgWidth: origWidth,
      imgHeight: origHeight,
    );
    return PromptGenerationResult(
      rawText: extracted.text!,
      finalPrompt: finalPrompt,
      usedKeyIndex: -1,
      usedModel: res.usedModel,
      origWidth: origWidth,
      origHeight: origHeight,
      serverQuota: res.quota,
    );
  }

  // ===================== Tab 2: Identity Fusion (Cloudflare Proxy Mode) =====================

  Future<IdentityFusionResult> generateIdentityFusionViaCloud({
    required String proxyBaseUrl,
    required String deviceId,
    required String visionModel,
    required Uint8List userOptBytes,
    required String userMime,
    required Uint8List targetOptBytes,
    required String targetMime,
    required int targetOrigWidth,
    required int targetOrigHeight,
    required IdentityTransferMode transferMode,
    String extraInstructions = '',
    CancelToken? cancelToken,
  }) async {
    final encoded = await Isolate.run(
      () => (
        userB64: base64Encode(userOptBytes),
        targetB64: base64Encode(targetOptBytes),
      ),
    );
    if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();

    final sysPrompt = buildIdentitySwapAnalysisPrompt(
      transferMode: transferMode,
      extraInstructions: extraInstructions,
      targetW: targetOrigWidth,
      targetH: targetOrigHeight,
    );

    final currentModel =
        visionModel.replaceFirst('models/', '').trim().isEmpty
            ? defaultModel
            : visionModel.replaceFirst('models/', '').trim();

    final payloadHighRes = <String, Object?>{
      'systemInstruction': <String, Object>{
        'parts': <Map<String, String>>[
          <String, String>{'text': sysPrompt},
        ],
      },
      'contents': <Map<String, Object>>[
        <String, Object>{
          'role': 'user',
          'parts': <Map<String, Object>>[
            const <String, Object>{
              'text':
                  'IMAGE 1 — IDENTITY REFERENCE PHOTO (THE USER — INSPECT THE FACE AT MAXIMUM DETAIL AND LOCK 100% OF EVERY CONCRETE ANATOMICAL FACIAL LANDMARK, HAIR, SKIN TONE & CLEAN-SHAVEN/FACIAL-HAIR STATE):',
            },
            <String, Object>{
              'inlineData': <String, String>{
                'mimeType': userMime,
                'data': encoded.userB64,
              },
            },
            const <String, Object>{
              'text':
                  "IMAGE 2 — TARGET BASE PHOTO TO EDIT IN-PLACE (KEEP THIS SCENE, BODY, POSE & OUTFIT INTACT AND PURGE 100% OF THIS PERSON'S HEAD, FACE, JAW, BEARD, HAIR & SUNGLASSES):",
            },
            <String, Object>{
              'inlineData': <String, String>{
                'mimeType': targetMime,
                'data': encoded.targetB64,
              },
            },
            const <String, Object>{
              'text':
                  'Analyze both photos with forensic precision and return the strict JSON object containing the 3-paragraph in-place Gemini App identity-lock prompt.',
            },
          ],
        },
      ],
      'generationConfig': <String, Object>{
        'temperature': 0.1,
        'topP': 0.95,
        'maxOutputTokens': 8192,
        'responseMimeType': 'application/json',
        'responseSchema': _identitySwapSchema,
        'mediaResolution': 'MEDIA_RESOLUTION_HIGH',
      },
      'safetySettings': _permissiveSafetySettings,
    };

    ({Map<String, dynamic> data, String usedModel, CloudQuotaSnapshot? quota}) res;
    try {
      res = await _postViaCloudProxy(
        proxyBaseUrl: proxyBaseUrl,
        deviceId: deviceId,
        model: currentModel,
        action: 'fusion',
        payload: payloadHighRes,
        cancelToken: cancelToken,
      );
    } on DioException catch (schemaErr) {
      if (CancelToken.isCancel(schemaErr)) {
        throw const GeminiCancelledException();
      }
      final payloadPlain = <String, Object?>{
        ...payloadHighRes,
        'generationConfig': <String, Object>{
          'temperature': 0.1,
          'topP': 0.95,
          'maxOutputTokens': 8192,
          'responseMimeType': 'application/json',
        },
      };
      res = await _postViaCloudProxy(
        proxyBaseUrl: proxyBaseUrl,
        deviceId: deviceId,
        model: currentModel,
        action: 'fusion',
        payload: payloadPlain,
        cancelToken: cancelToken,
      );
    }

    if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();
    final extracted = _extractResponseText(res.data);
    if (extracted.text == null) {
      throw GeminiApiException(
        kind: GeminiErrorKind.safetyBlocked,
        technicalDetail: extracted.error,
        usedBuiltInKeys: true,
      );
    }

    final parsed = extractJson(extracted.text!) ?? <String, dynamic>{};
    final notes = (parsed['identity_lock_notes']?.toString() ?? '').trim();
    final finalPrompt =
        (parsed['final_prompt']?.toString() ?? extracted.text!).trim();

    return IdentityFusionResult(
      finalPrompt: finalPrompt,
      identityLockNotes: notes,
      usedKeyIndex: -1,
      visionModel: res.usedModel,
      serverQuota: res.quota,
    );
  }

  // ===================== Prompt Refinement (Cloudflare Proxy Mode) =====================

  Future<RefinePromptResult> refinePromptViaCloud({
    required String proxyBaseUrl,
    required String deviceId,
    required String modelName,
    required RefineAction action,
    required String currentPrompt,
    CancelToken? cancelToken,
  }) async {
    final prompt = buildRefinePrompt(action, currentPrompt);
    final currentModel =
        modelName.replaceFirst('models/', '').trim().isEmpty
            ? defaultModel
            : modelName.replaceFirst('models/', '').trim();

    final res = await _postViaCloudProxy(
      proxyBaseUrl: proxyBaseUrl,
      deviceId: deviceId,
      model: currentModel,
      action: 'refine',
      cancelToken: cancelToken,
      payload: <String, Object?>{
        'contents': <Map<String, Object>>[
          <String, Object>{
            'role': 'user',
            'parts': <Map<String, String>>[
              <String, String>{'text': prompt},
            ],
          },
        ],
        'generationConfig': const <String, Object>{
          'temperature': 0.25,
          'maxOutputTokens': 4096,
        },
        'safetySettings': _permissiveSafetySettings,
      },
    );

    final extracted = _extractResponseText(res.data);
    if (extracted.text == null) {
      throw GeminiApiException(
        kind: GeminiErrorKind.safetyBlocked,
        technicalDetail: extracted.error,
        usedBuiltInKeys: true,
      );
    }
    return RefinePromptResult(
      refinedText: extracted.text!.trim(),
      usedKeyIndex: -1,
      usedModel: res.usedModel,
      serverQuota: res.quota,
    );
  }

  // ===================== Tab 1: Extract Prompt (Direct Personal Key Mode) =====================

  Future<PromptGenerationResult> generatePromptFromImage({
    required List<String> apiKeys,
    required String modelName,
    required Uint8List optimizedBytes,
    required String mimeType,
    required int origWidth,
    required int origHeight,
    required PromptMode mode,
    TargetPlatformPreset platform = TargetPlatformPreset.geminiApp,
    String customInstructions = '',
    bool silentBuiltInMode = false,
    CancelToken? cancelToken,
    KeyRotatedCallback? onKeyRotated,
    ModelFallbackCallback? onModelFallback,
  }) async {
    final keys = apiKeys.map((k) => k.trim()).where((k) => k.isNotEmpty).toList();
    if (keys.isEmpty) {
      throw GeminiApiException(
        kind: GeminiErrorKind.invalidKey,
        technicalDetail:
            'No API keys configured. Please add at least one key in Settings.',
        usedBuiltInKeys: silentBuiltInMode,
      );
    }

    final b64 = await Isolate.run(() => base64Encode(optimizedBytes));
    if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();

    final built = buildSystemInstruction(
      mode: mode,
      platform: platform,
      customInstructions: customInstructions,
      imgWidth: origWidth,
      imgHeight: origHeight,
    );

    final contents = <Map<String, Object>>[
      <String, Object>{
        'role': 'user',
        'parts': <Map<String, Object>>[
          const <String, Object>{
            'text':
                'Analyze the attached image carefully and return the requested JSON object.',
          },
          <String, Object>{
            'inlineData': <String, String>{
              'mimeType': mimeType,
              'data': b64,
            },
          },
        ],
      },
    ];

    var currentModel =
        modelName.replaceFirst('models/', '').trim().isEmpty
            ? defaultModel
            : modelName.replaceFirst('models/', '').trim();
    final triedModels = <String>{currentModel};
    Object? lastError;

    for (var idx = 0; idx < keys.length; idx++) {
      if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();
      final key = keys[idx];
      var attempt = 0;

      while (attempt < 2) {
        if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();
        attempt++;
        try {
          Map<String, dynamic> respData;
          final payloadWithSchema = <String, Object?>{
            'systemInstruction': <String, Object>{
              'parts': <Map<String, String>>[
                <String, String>{'text': built.systemPrompt},
              ],
            },
            'contents': contents,
            'generationConfig': <String, Object>{
              'temperature': built.temperature,
              'topP': 0.95,
              'maxOutputTokens': 8192,
              'responseMimeType': 'application/json',
              'responseSchema': _promptResultSchema,
            },
            'safetySettings': _permissiveSafetySettings,
          };

          try {
            respData = await _postGenerateContent(
              apiKey: key,
              model: currentModel,
              payload: payloadWithSchema,
              cancelToken: cancelToken,
            );
          } catch (schemaErr) {
            if (schemaErr is DioException && CancelToken.isCancel(schemaErr)) {
              throw const GeminiCancelledException();
            }
            if (isSchemaOrMediaResolutionArgError(schemaErr)) {
              final payloadPlain = <String, Object?>{
                ...payloadWithSchema,
                'generationConfig': <String, Object>{
                  'temperature': built.temperature,
                  'topP': 0.95,
                  'maxOutputTokens': 8192,
                  'responseMimeType': 'application/json',
                },
              };
              respData = await _postGenerateContent(
                apiKey: key,
                model: currentModel,
                payload: payloadPlain,
                cancelToken: cancelToken,
              );
            } else {
              rethrow;
            }
          }

          if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();
          final extracted = _extractResponseText(respData);
          if (extracted.text != null) {
            final finalPrompt = postprocessGeneration(
              rawText: extracted.text!,
              mode: mode,
              platform: platform,
              imgWidth: origWidth,
              imgHeight: origHeight,
            );
            return PromptGenerationResult(
              rawText: extracted.text!,
              finalPrompt: finalPrompt,
              usedKeyIndex: idx,
              usedModel: currentModel,
              origWidth: origWidth,
              origHeight: origHeight,
            );
          }
          throw GeminiApiException(
            kind: GeminiErrorKind.safetyBlocked,
            technicalDetail: extracted.error,
            usedBuiltInKeys: silentBuiltInMode,
          );
        } on GeminiCancelledException {
          rethrow;
        } on GeminiApiException {
          rethrow;
        } catch (exc) {
          if (exc is DioException && CancelToken.isCancel(exc)) {
            throw const GeminiCancelledException();
          }
          lastError = exc;

          if (isModelNotFoundError(exc)) {
            final nxt = _nextFallbackModel(currentModel, triedModels);
            if (nxt != null) {
              final oldM = currentModel;
              currentModel = nxt;
              triedModels.add(nxt);
              onModelFallback?.call(oldM, nxt);
              attempt = 0;
              continue;
            }
            throw _buildTypedException(
              exc,
              silentBuiltInMode: silentBuiltInMode,
              keyIdx: idx,
              model: currentModel,
            );
          }

          if (isQuotaError(exc)) {
            if (idx < keys.length - 1) {
              onKeyRotated?.call(idx, idx + 1, 'quota');
              break;
            }
            throw _buildTypedException(
              exc,
              silentBuiltInMode: silentBuiltInMode,
              keyIdx: idx,
              model: currentModel,
            );
          }

          if (isInvalidKeyError(exc)) {
            if (idx < keys.length - 1) {
              onKeyRotated?.call(idx, idx + 1, 'invalid');
              break;
            }
            throw _buildTypedException(
              exc,
              silentBuiltInMode: silentBuiltInMode,
              keyIdx: idx,
              model: currentModel,
            );
          }

          if (isTransientError(exc)) {
            final nxt = _nextFallbackModel(currentModel, triedModels);
            if (nxt != null && !isNetworkError(exc)) {
              final oldM = currentModel;
              currentModel = nxt;
              triedModels.add(nxt);
              onModelFallback?.call(oldM, nxt);
              attempt = 0;
              continue;
            }
            if (attempt < 2) {
              await Future<void>.delayed(const Duration(milliseconds: 1000));
              continue;
            }
          }

          throw _buildTypedException(
            exc,
            silentBuiltInMode: silentBuiltInMode,
            keyIdx: idx,
            model: currentModel,
          );
        }
      }
    }

    throw _buildTypedException(
      lastError ?? 'All API keys failed or hit quota.',
      silentBuiltInMode: silentBuiltInMode,
      keyIdx: keys.length - 1,
      model: currentModel,
    );
  }

  // ===================== Tab 2: Dual-Image Identity Fusion (Direct Personal Key Mode) =====================

  Future<IdentityFusionResult> generateIdentityFusionPrompt({
    required List<String> apiKeys,
    required String visionModel,
    required Uint8List userOptBytes,
    required String userMime,
    required Uint8List targetOptBytes,
    required String targetMime,
    required int targetOrigWidth,
    required int targetOrigHeight,
    required IdentityTransferMode transferMode,
    String extraInstructions = '',
    bool silentBuiltInMode = false,
    CancelToken? cancelToken,
    KeyRotatedCallback? onKeyRotated,
    ModelFallbackCallback? onModelFallback,
  }) async {
    final keys = apiKeys.map((k) => k.trim()).where((k) => k.isNotEmpty).toList();
    if (keys.isEmpty) {
      throw GeminiApiException(
        kind: GeminiErrorKind.invalidKey,
        technicalDetail:
            'No API keys configured. Please add at least one key in Settings.',
        usedBuiltInKeys: silentBuiltInMode,
      );
    }

    final encoded = await Isolate.run(
      () => (
        userB64: base64Encode(userOptBytes),
        targetB64: base64Encode(targetOptBytes),
      ),
    );
    if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();

    final sysPrompt = buildIdentitySwapAnalysisPrompt(
      transferMode: transferMode,
      extraInstructions: extraInstructions,
      targetW: targetOrigWidth,
      targetH: targetOrigHeight,
    );

    final contents = <Map<String, Object>>[
      <String, Object>{
        'role': 'user',
        'parts': <Map<String, Object>>[
          const <String, Object>{
            'text':
                'IMAGE 1 — IDENTITY REFERENCE PHOTO (THE USER — INSPECT THE FACE AT MAXIMUM DETAIL AND LOCK 100% OF EVERY CONCRETE ANATOMICAL FACIAL LANDMARK, HAIR, SKIN TONE & CLEAN-SHAVEN/FACIAL-HAIR STATE):',
          },
          <String, Object>{
            'inlineData': <String, String>{
              'mimeType': userMime,
              'data': encoded.userB64,
            },
          },
          const <String, Object>{
            'text':
                "IMAGE 2 — TARGET BASE PHOTO TO EDIT IN-PLACE (KEEP THIS SCENE, BODY, POSE & OUTFIT INTACT AND PURGE 100% OF THIS PERSON'S HEAD, FACE, JAW, BEARD, HAIR & SUNGLASSES):",
          },
          <String, Object>{
            'inlineData': <String, String>{
              'mimeType': targetMime,
              'data': encoded.targetB64,
            },
          },
          const <String, Object>{
            'text':
                'Analyze both photos with forensic precision and return the strict JSON object containing the 3-paragraph in-place Gemini App identity-lock prompt.',
          },
        ],
      },
    ];

    var currentModel =
        visionModel.replaceFirst('models/', '').trim().isEmpty
            ? defaultModel
            : visionModel.replaceFirst('models/', '').trim();
    final triedModels = <String>{currentModel};
    String? rawText;
    var usedKeyIdx = 0;
    Object? lastError;

    for (var idx = 0; idx < keys.length; idx++) {
      if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();
      final key = keys[idx];
      var attempt = 0;

      while (attempt < 2) {
        if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();
        attempt++;
        try {
          Map<String, dynamic> respData;
          final payloadHighRes = <String, Object?>{
            'systemInstruction': <String, Object>{
              'parts': <Map<String, String>>[
                <String, String>{'text': sysPrompt},
              ],
            },
            'contents': contents,
            'generationConfig': <String, Object>{
              'temperature': 0.1,
              'topP': 0.95,
              'maxOutputTokens': 8192,
              'responseMimeType': 'application/json',
              'responseSchema': _identitySwapSchema,
              'mediaResolution': 'MEDIA_RESOLUTION_HIGH',
            },
            'safetySettings': _permissiveSafetySettings,
          };

          try {
            respData = await _postGenerateContent(
              apiKey: key,
              model: currentModel,
              payload: payloadHighRes,
              cancelToken: cancelToken,
            );
          } catch (schemaErr) {
            if (schemaErr is DioException && CancelToken.isCancel(schemaErr)) {
              throw const GeminiCancelledException();
            }
            if (isSchemaOrMediaResolutionArgError(schemaErr)) {
              final payloadPlain = <String, Object?>{
                ...payloadHighRes,
                'generationConfig': <String, Object>{
                  'temperature': 0.1,
                  'topP': 0.95,
                  'maxOutputTokens': 8192,
                  'responseMimeType': 'application/json',
                },
              };
              respData = await _postGenerateContent(
                apiKey: key,
                model: currentModel,
                payload: payloadPlain,
                cancelToken: cancelToken,
              );
            } else {
              rethrow;
            }
          }

          final extracted = _extractResponseText(respData);
          if (extracted.text != null) {
            rawText = extracted.text;
            usedKeyIdx = idx;
            break;
          }
          throw GeminiApiException(
            kind: GeminiErrorKind.safetyBlocked,
            technicalDetail: extracted.error,
            usedBuiltInKeys: silentBuiltInMode,
          );
        } on GeminiCancelledException {
          rethrow;
        } on GeminiApiException {
          rethrow;
        } catch (exc) {
          if (exc is DioException && CancelToken.isCancel(exc)) {
            throw const GeminiCancelledException();
          }
          lastError = exc;

          if (isModelNotFoundError(exc) ||
              (isTransientError(exc) && !isNetworkError(exc))) {
            final nxt = _nextFallbackModel(currentModel, triedModels);
            if (nxt != null) {
              final oldM = currentModel;
              currentModel = nxt;
              triedModels.add(nxt);
              onModelFallback?.call(oldM, nxt);
              attempt = 0;
              continue;
            }
          }

          if (isQuotaError(exc) || isInvalidKeyError(exc)) {
            if (idx < keys.length - 1) {
              final reason = isQuotaError(exc) ? 'quota' : 'invalid';
              onKeyRotated?.call(idx, idx + 1, reason);
              break;
            }
            throw _buildTypedException(
              exc,
              silentBuiltInMode: silentBuiltInMode,
              keyIdx: idx,
              model: currentModel,
            );
          }

          if (isTransientError(exc) && attempt < 2) {
            await Future<void>.delayed(const Duration(milliseconds: 1000));
            continue;
          }

          throw _buildTypedException(
            exc,
            silentBuiltInMode: silentBuiltInMode,
            keyIdx: idx,
            model: currentModel,
          );
        }
      }

      if (rawText != null) break;
    }

    if (rawText == null) {
      throw _buildTypedException(
        lastError ?? 'All API keys failed.',
        silentBuiltInMode: silentBuiltInMode,
        keyIdx: keys.length - 1,
        model: currentModel,
      );
    }

    final parsed = extractJson(rawText) ?? <String, dynamic>{};
    final notes = (parsed['identity_lock_notes']?.toString() ?? '').trim();
    final finalPrompt = (parsed['final_prompt']?.toString() ?? rawText).trim();

    return IdentityFusionResult(
      finalPrompt: finalPrompt,
      identityLockNotes: notes,
      usedKeyIndex: usedKeyIdx,
      visionModel: currentModel,
    );
  }

  // ===================== One-Click AI Prompt Refinement (Direct Personal Key Mode) =====================

  Future<RefinePromptResult> refinePrompt({
    required List<String> apiKeys,
    required String modelName,
    required RefineAction action,
    required String currentPrompt,
    bool silentBuiltInMode = false,
    CancelToken? cancelToken,
    KeyRotatedCallback? onKeyRotated,
  }) async {
    final keys = apiKeys.map((k) => k.trim()).where((k) => k.isNotEmpty).toList();
    if (keys.isEmpty) {
      throw GeminiApiException(
        kind: GeminiErrorKind.invalidKey,
        technicalDetail: 'No API keys configured.',
        usedBuiltInKeys: silentBuiltInMode,
      );
    }

    final prompt = buildRefinePrompt(action, currentPrompt);
    var currentModel =
        modelName.replaceFirst('models/', '').trim().isEmpty
            ? defaultModel
            : modelName.replaceFirst('models/', '').trim();
    final triedModels = <String>{currentModel};
    Object? lastErr;

    for (var idx = 0; idx < keys.length; idx++) {
      if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();
      final key = keys[idx];

      while (true) {
        if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();
        try {
          final respData = await _postGenerateContent(
            apiKey: key,
            model: currentModel,
            cancelToken: cancelToken,
            payload: <String, Object?>{
              'contents': <Map<String, Object>>[
                <String, Object>{
                  'role': 'user',
                  'parts': <Map<String, String>>[
                    <String, String>{'text': prompt},
                  ],
                },
              ],
              'generationConfig': const <String, Object>{
                'temperature': 0.25,
                'maxOutputTokens': 4096,
              },
              'safetySettings': _permissiveSafetySettings,
            },
          );
          final extracted = _extractResponseText(respData);
          if (extracted.text != null) {
            return RefinePromptResult(
              refinedText: extracted.text!.trim(),
              usedKeyIndex: idx,
              usedModel: currentModel,
            );
          }
          throw GeminiApiException(
            kind: GeminiErrorKind.safetyBlocked,
            technicalDetail: extracted.error,
            usedBuiltInKeys: silentBuiltInMode,
          );
        } on GeminiCancelledException {
          rethrow;
        } on GeminiApiException {
          rethrow;
        } catch (exc) {
          if (exc is DioException && CancelToken.isCancel(exc)) {
            throw const GeminiCancelledException();
          }
          lastErr = exc;
          if (isModelNotFoundError(exc) ||
              (isTransientError(exc) && !isNetworkError(exc))) {
            final nxt = _nextFallbackModel(currentModel, triedModels);
            if (nxt != null) {
              currentModel = nxt;
              triedModels.add(nxt);
              continue;
            }
          }
          if ((isQuotaError(exc) || isInvalidKeyError(exc)) &&
              idx < keys.length - 1) {
            final reason = isQuotaError(exc) ? 'quota' : 'invalid';
            onKeyRotated?.call(idx, idx + 1, reason);
            break;
          }
          throw _buildTypedException(
            exc,
            silentBuiltInMode: silentBuiltInMode,
            keyIdx: idx,
            model: currentModel,
          );
        }
      }
    }

    throw _buildTypedException(
      lastErr ?? 'All API keys failed.',
      silentBuiltInMode: silentBuiltInMode,
      keyIdx: keys.length - 1,
      model: currentModel,
    );
  }

  // ===================== Key Health Test & Live Models Fetch =====================

  Future<KeyTestResult> testApiKey({
    required String apiKey,
    String modelName = defaultModel,
    CancelToken? cancelToken,
  }) async {
    final sw = Stopwatch()..start();
    final targetModel =
        modelName.replaceFirst('models/', '').trim().isEmpty
            ? defaultModel
            : modelName.replaceFirst('models/', '').trim();

    final payload = <String, Object?>{
      'contents': const <Map<String, Object>>[
        <String, Object>{
          'role': 'user',
          'parts': <Map<String, String>>[
            <String, String>{'text': 'Reply with one word: OK'},
          ],
        },
      ],
      'generationConfig': const <String, Object>{
        'maxOutputTokens': 64,
        'temperature': 0.0,
      },
    };

    try {
      Map<String, dynamic> respData;
      try {
        respData = await _postGenerateContent(
          apiKey: apiKey,
          model: targetModel,
          payload: payload,
          cancelToken: cancelToken,
          timeout: const Duration(seconds: 15),
        );
      } catch (innerErr) {
        if ((isModelNotFoundError(innerErr) || isTransientError(innerErr)) &&
            targetModel != defaultModel) {
          respData = await _postGenerateContent(
            apiKey: apiKey,
            model: defaultModel,
            payload: payload,
            cancelToken: cancelToken,
            timeout: const Duration(seconds: 15),
          );
        } else {
          rethrow;
        }
      }

      sw.stop();
      final extracted = _extractResponseText(respData);
      if (extracted.text != null) {
        return KeyTestResult(
          health: ApiKeyHealth.working,
          latencyMs: sw.elapsedMilliseconds,
          message: 'Active & working (${sw.elapsedMilliseconds} ms)',
        );
      }
      return KeyTestResult(
        health: ApiKeyHealth.invalid,
        latencyMs: sw.elapsedMilliseconds,
        message: extracted.error,
      );
    } catch (exc) {
      sw.stop();
      if (isQuotaError(exc)) {
        return KeyTestResult(
          health: ApiKeyHealth.quota,
          latencyMs: sw.elapsedMilliseconds,
          message:
              'Key is valid, but quota/rate-limit is exhausted.\n${extractGeminiErrorMessage(exc)}',
        );
      }
      return KeyTestResult(
        health: ApiKeyHealth.invalid,
        latencyMs: sw.elapsedMilliseconds,
        message: extractGeminiErrorMessage(exc),
      );
    }
  }

  Future<List<String>> fetchLiveFreeTierModels({
    required List<String> apiKeys,
    CancelToken? cancelToken,
  }) async {
    final keys = apiKeys.map((k) => k.trim()).where((k) => k.isNotEmpty).toList();
    if (keys.isEmpty) {
      throw Exception('No API keys configured.');
    }

    var lastErr = '';
    for (final key in keys) {
      if (cancelToken?.isCancelled == true) throw const GeminiCancelledException();
      try {
        final resp = await _dio.get<Map<String, dynamic>>(
          '/models',
          queryParameters: const <String, Object>{
            'pageSize': 200,
          },
          cancelToken: cancelToken,
          options: Options(
            receiveTimeout: const Duration(seconds: 20),
            headers: <String, Object>{
              'x-goog-api-key': key,
            },
          ),
        );
        final list = resp.data?['models'];
        final rawNames = <String>[];
        if (list is List<dynamic>) {
          for (final item in list) {
            if (item is Map<String, dynamic>) {
              final methods = item['supportedGenerationMethods'];
              final name = (item['name']?.toString() ?? '')
                  .replaceFirst('models/', '')
                  .trim();
              final supportsGenerate = methods is! List<dynamic> ||
                  methods.isEmpty ||
                  methods.contains('generateContent');
              if (supportsGenerate && name.isNotEmpty) {
                rawNames.add(name);
              }
            }
          }
        }
        final models = filterAndSortModels(rawNames);
        if (models.isNotEmpty) return models;
        lastErr = 'No compatible Free-Tier Gemini vision models returned.';
      } catch (exc) {
        lastErr = extractGeminiErrorMessage(exc);
      }
    }

    throw Exception(lastErr.isNotEmpty ? lastErr : 'Failed to fetch live models.');
  }
}
