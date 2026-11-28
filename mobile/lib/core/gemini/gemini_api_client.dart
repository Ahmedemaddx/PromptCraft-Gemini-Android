/// Direct Google Gemini REST API (v1beta) Client with Multi-Key Auto-Failover,
/// Live Model Fallback Chain, Real CancelToken Support, and Isolate Base64 Encoding.
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../constants/app_constants.dart';
import '../prompt_engine/prompt_engine.dart';
import 'error_classifier.dart';

typedef KeyRotatedCallback = void Function(int skippedIdx, int nextIdx, String reason);
typedef ModelFallbackCallback = void Function(String oldModel, String newModel);

class PromptGenerationResult {
  const PromptGenerationResult({
    required this.rawText,
    required this.finalPrompt,
    required this.usedKeyIndex,
    required this.usedModel,
    required this.origWidth,
    required this.origHeight,
  });

  final String rawText;
  final String finalPrompt;
  final int usedKeyIndex;
  final String usedModel;
  final int origWidth;
  final int origHeight;
}

class IdentityFusionResult {
  const IdentityFusionResult({
    required this.finalPrompt,
    required this.identityLockNotes,
    required this.usedKeyIndex,
    required this.visionModel,
  });

  final String finalPrompt;
  final String identityLockNotes;
  final int usedKeyIndex;
  final String visionModel;
}

class RefinePromptResult {
  const RefinePromptResult({
    required this.refinedText,
    required this.usedKeyIndex,
    required this.usedModel,
  });

  final String refinedText;
  final int usedKeyIndex;
  final String usedModel;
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
            Dio(
              BaseOptions(
                baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
                connectTimeout: const Duration(seconds: 20),
                receiveTimeout: const Duration(seconds: 50),
                sendTimeout: const Duration(seconds: 45),
                headers: const <String, Object>{
                  'Content-Type': 'application/json',
                },
              ),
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
      error: 'The model returned an empty response.\n\n'
          'Finish Reason: $finishReason\n'
          'Block Reason: $blockReason\n\n'
          'This can happen if the image was blocked by safety filters or the output limit was reached.',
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
      queryParameters: <String, Object>{'key': apiKey.trim()},
      data: payload,
      cancelToken: cancelToken,
      options: Options(receiveTimeout: timeout, sendTimeout: timeout),
    );
    return resp.data ?? <String, dynamic>{};
  }

  // ===================== Tab 1: Extract Prompt from Image =====================

  Future<PromptGenerationResult> generatePromptFromImage({
    required List<String> apiKeys,
    required String modelName,
    required Uint8List optimizedBytes,
    required String mimeType,
    required int origWidth,
    required int origHeight,
    required PromptMode mode,
    required TargetPlatformPreset platform,
    String customInstructions = '',
    CancelToken? cancelToken,
    KeyRotatedCallback? onKeyRotated,
    ModelFallbackCallback? onModelFallback,
  }) async {
    final keys = apiKeys.map((k) => k.trim()).where((k) => k.isNotEmpty).toList();
    if (keys.isEmpty) {
      throw Exception('No API keys configured. Please add at least one key in Settings.');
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
            'text': 'Analyze the attached image carefully and return the requested JSON object.',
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
          throw Exception(extracted.error);
        } on GeminiCancelledException {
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
            throw Exception(
              "Model '$currentModel' is unavailable:\n${extractGeminiErrorMessage(exc)}",
            );
          }

          if (isQuotaError(exc)) {
            if (idx < keys.length - 1) {
              onKeyRotated?.call(idx, idx + 1, 'quota');
              break;
            }
            throw Exception(
              'API key #${idx + 1} quota/rate-limit exhausted (Model: $currentModel).\n\n${extractGeminiErrorMessage(exc)}',
            );
          }

          if (isInvalidKeyError(exc)) {
            if (idx < keys.length - 1) {
              onKeyRotated?.call(idx, idx + 1, 'invalid');
              break;
            }
            throw Exception(
              'API key #${idx + 1} is invalid or unauthorized.\n\n${extractGeminiErrorMessage(exc)}',
            );
          }

          if (isTransientError(exc)) {
            final nxt = _nextFallbackModel(currentModel, triedModels);
            if (nxt != null) {
              final oldM = currentModel;
              currentModel = nxt;
              triedModels.add(nxt);
              onModelFallback?.call(oldM, nxt);
              attempt = 0;
              continue;
            }
            if (attempt < 2) {
              await Future<void>.delayed(const Duration(milliseconds: 1200));
              continue;
            }
          }

          throw Exception(
            'Error (Key #${idx + 1} | Model: $currentModel):\n${extractGeminiErrorMessage(exc)}',
          );
        }
      }
    }

    throw Exception(
      'All ${keys.length} API key(s) failed or hit quota.\nLast error: ${extractGeminiErrorMessage(lastError ?? "Unknown")}',
    );
  }

  // ===================== Tab 2: Dual-Image Identity Fusion =====================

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
    CancelToken? cancelToken,
    KeyRotatedCallback? onKeyRotated,
    ModelFallbackCallback? onModelFallback,
  }) async {
    final keys = apiKeys.map((k) => k.trim()).where((k) => k.isNotEmpty).toList();
    if (keys.isEmpty) {
      throw Exception('No API keys configured. Please add at least one key in Settings.');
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
          throw Exception(extracted.error);
        } on GeminiCancelledException {
          rethrow;
        } catch (exc) {
          if (exc is DioException && CancelToken.isCancel(exc)) {
            throw const GeminiCancelledException();
          }
          lastError = exc;

          if (isModelNotFoundError(exc) || isTransientError(exc)) {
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
            throw Exception(
              'Key #${idx + 1} failed ($currentModel):\n${extractGeminiErrorMessage(exc)}',
            );
          }

          if (isTransientError(exc) && attempt < 2) {
            await Future<void>.delayed(const Duration(milliseconds: 1200));
            continue;
          }

          throw Exception(
            'Error ($currentModel):\n${extractGeminiErrorMessage(exc)}',
          );
        }
      }

      if (rawText != null) break;
    }

    if (rawText == null) {
      throw Exception(
        'All keys failed.\nLast error: ${extractGeminiErrorMessage(lastError ?? "Unknown")}',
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

  // ===================== One-Click AI Prompt Refinement =====================

  Future<RefinePromptResult> refinePrompt({
    required List<String> apiKeys,
    required String modelName,
    required RefineAction action,
    required String currentPrompt,
    CancelToken? cancelToken,
    KeyRotatedCallback? onKeyRotated,
  }) async {
    final keys = apiKeys.map((k) => k.trim()).where((k) => k.isNotEmpty).toList();
    if (keys.isEmpty) {
      throw Exception('No API keys configured.');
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
          throw Exception(extracted.error);
        } catch (exc) {
          if (exc is DioException && CancelToken.isCancel(exc)) {
            throw const GeminiCancelledException();
          }
          lastErr = exc;
          if (isModelNotFoundError(exc) || isTransientError(exc)) {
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
          throw Exception(extractGeminiErrorMessage(exc));
        }
      }
    }

    throw Exception(
      'All keys failed.\nLast error: ${extractGeminiErrorMessage(lastErr ?? "Unknown")}',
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
          queryParameters: <String, Object>{
            'key': key,
            'pageSize': 200,
          },
          cancelToken: cancelToken,
          options: Options(receiveTimeout: const Duration(seconds: 20)),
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
