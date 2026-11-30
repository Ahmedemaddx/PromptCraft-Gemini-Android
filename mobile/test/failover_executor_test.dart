import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:promptcraft_mobile/core/constants/app_constants.dart';
import 'package:promptcraft_mobile/core/gemini/error_classifier.dart';
import 'package:promptcraft_mobile/core/gemini/gemini_api_client.dart';

class _FakeGeminiAdapter implements HttpClientAdapter {
  _FakeGeminiAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Map<String, Object?> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

void main() {
  group('GeminiApiClient Resilient Failover & Fallback', () {
    test('rotates automatically from quota-exhausted key #1 to healthy key #2 using x-goog-api-key header', () async {
      final usedKeys = <String>[];
      final rotations = <String>[];

      final dio = Dio(BaseOptions(baseUrl: 'https://generativelanguage.googleapis.com/v1beta'));
      dio.httpClientAdapter = _FakeGeminiAdapter((options) async {
        final key = options.headers['x-goog-api-key']?.toString() ?? '';
        usedKeys.add(key);
        if (key == 'KEY_QUOTA') {
          return _jsonResponse(
            <String, Object?>{
              'error': <String, Object?>{
                'code': 429,
                'status': 'RESOURCE_EXHAUSTED',
                'message': 'Quota exceeded for requests per day',
              },
            },
            statusCode: 429,
          );
        }
        return _jsonResponse(<String, Object?>{
          'candidates': <Map<String, Object?>>[
            <String, Object?>{
              'finishReason': 'STOP',
              'content': <String, Object?>{
                'parts': <Map<String, Object?>>[
                  <String, Object?>{'thought': true, 'text': 'internal reasoning...'},
                  <String, Object?>{
                    'text': '{"person_count": 1, "prompt_body": "Tailored charcoal blazer in soft window light."}',
                  },
                ],
              },
            },
          ],
        });
      });

      final client = GeminiApiClient(dio: dio);
      final res = await client.generatePromptFromImage(
        apiKeys: const <String>['KEY_QUOTA', 'KEY_GOOD'],
        modelName: 'gemini-2.5-flash',
        optimizedBytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
        mimeType: 'image/jpeg',
        origWidth: 1080,
        origHeight: 1350,
        mode: PromptMode.identityLock,
        onKeyRotated: (skipped, next, reason) {
          rotations.add('$skipped->$next:$reason');
        },
      );

      expect(usedKeys, <String>['KEY_QUOTA', 'KEY_GOOD']);
      expect(rotations, <String>['0->1:quota']);
      expect(res.usedKeyIndex, 1);
      expect(res.finalPrompt, startsWith('Strict 1:1 Facial Identity Lock:'));
      expect(res.finalPrompt, contains('Tailored charcoal blazer'));
      expect(res.finalPrompt, isNot(contains('internal reasoning')));
    });

    test('throws typed GeminiApiException(dailyQuota) when all keys exhaust daily quota in silent built-in mode', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://generativelanguage.googleapis.com/v1beta'));
      dio.httpClientAdapter = _FakeGeminiAdapter((options) async {
        return _jsonResponse(
          <String, Object?>{
            'error': <String, Object?>{
              'code': 429,
              'status': 'RESOURCE_EXHAUSTED',
              'message': 'Quota exceeded for requests per day',
            },
          },
          statusCode: 429,
        );
      });

      final client = GeminiApiClient(dio: dio);
      await expectLater(
        () => client.generatePromptFromImage(
          apiKeys: const <String>['K1', 'K2', 'K3'],
          modelName: 'gemini-2.5-flash',
          optimizedBytes: Uint8List.fromList(<int>[1, 2, 3]),
          mimeType: 'image/jpeg',
          origWidth: 1080,
          origHeight: 1350,
          mode: PromptMode.exactReplica,
          silentBuiltInMode: true,
        ),
        throwsA(
          isA<GeminiApiException>()
              .having((e) => e.kind, 'kind', GeminiErrorKind.dailyQuota)
              .having((e) => e.usedBuiltInKeys, 'usedBuiltInKeys', isTrue)
              .having((e) => e.shouldSuggestOwnKey, 'shouldSuggestOwnKey', isTrue),
        ),
      );
    });

    test('falls back to next verified model on 404 model not found', () async {
      final triedPaths = <String>[];
      final fallbacks = <String>[];

      final dio = Dio(BaseOptions(baseUrl: 'https://generativelanguage.googleapis.com/v1beta'));
      dio.httpClientAdapter = _FakeGeminiAdapter((options) async {
        triedPaths.add(options.path);
        if (options.path.contains('gemini-2.5-flash')) {
          return _jsonResponse(
            <String, Object?>{
              'error': <String, Object?>{
                'code': 404,
                'status': 'NOT_FOUND',
                'message': 'Model is not found',
              },
            },
            statusCode: 404,
          );
        }
        return _jsonResponse(<String, Object?>{
          'candidates': <Map<String, Object?>>[
            <String, Object?>{
              'finishReason': 'STOP',
              'content': <String, Object?>{
                'parts': <Map<String, Object?>>[
                  <String, Object?>{
                    'text': '{"person_count": 0, "prompt_body": "Architectural concrete courtyard at dusk."}',
                  },
                ],
              },
            },
          ],
        });
      });

      final client = GeminiApiClient(dio: dio);
      final res = await client.generatePromptFromImage(
        apiKeys: const <String>['KEY_GOOD'],
        modelName: 'gemini-2.5-flash',
        optimizedBytes: Uint8List.fromList(<int>[1, 2, 3]),
        mimeType: 'image/jpeg',
        origWidth: 1920,
        origHeight: 1080,
        mode: PromptMode.exactReplica,
        onModelFallback: (oldM, newM) => fallbacks.add('$oldM->$newM'),
      );

      expect(triedPaths.length, 2);
      expect(fallbacks, <String>['gemini-2.5-flash->gemini-3-flash-preview']);
      expect(res.usedModel, 'gemini-3-flash-preview');
      expect(res.finalPrompt, 'Architectural concrete courtyard at dusk.');
    });

    test('gracefully retries plain JSON when model rejects mediaResolution or schema', () async {
      var callCount = 0;

      final dio = Dio(BaseOptions(baseUrl: 'https://generativelanguage.googleapis.com/v1beta'));
      dio.httpClientAdapter = _FakeGeminiAdapter((options) async {
        callCount++;
        final data = options.data as Map<String, Object?>;
        final genCfg = data['generationConfig'] as Map<String, Object?>;
        if (genCfg.containsKey('mediaResolution')) {
          return _jsonResponse(
            <String, Object?>{
              'error': <String, Object?>{
                'code': 400,
                'status': 'INVALID_ARGUMENT',
                'message': 'Unknown field mediaResolution in generationConfig',
              },
            },
            statusCode: 400,
          );
        }
        return _jsonResponse(<String, Object?>{
          'candidates': <Map<String, Object?>>[
            <String, Object?>{
              'finishReason': 'STOP',
              'content': <String, Object?>{
                'parts': <Map<String, Object?>>[
                  <String, Object?>{
                    'text':
                        '{"identity_lock_notes": "Locked clean-shaven jaw & wavy hair; purged sunglasses.", "final_prompt": "Strict 1:1 Facial Identity Lock (In-Place Photo Edit): Use Image 1..."}',
                  },
                ],
              },
            },
          ],
        });
      });

      final client = GeminiApiClient(dio: dio);
      final res = await client.generateIdentityFusionPrompt(
        apiKeys: const <String>['KEY_GOOD'],
        visionModel: 'gemini-2.5-flash',
        userOptBytes: Uint8List.fromList(<int>[1, 2]),
        userMime: 'image/jpeg',
        targetOptBytes: Uint8List.fromList(<int>[3, 4]),
        targetMime: 'image/jpeg',
        targetOrigWidth: 1080,
        targetOrigHeight: 1350,
        transferMode: IdentityTransferMode.fullSceneOutfit,
      );

      expect(callCount, 2);
      expect(res.identityLockNotes, contains('Locked clean-shaven jaw'));
      expect(res.finalPrompt, startsWith('Strict 1:1 Facial Identity Lock'));
    });
  });
}
