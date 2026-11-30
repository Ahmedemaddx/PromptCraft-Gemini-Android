import 'package:flutter_test/flutter_test.dart';
import 'package:promptcraft_mobile/core/constants/app_constants.dart';
import 'package:promptcraft_mobile/core/gemini/error_classifier.dart';

void main() {
  group('Free-Tier Model Filter & Priority Sorter', () {
    test('excludes retired, paid, pro, and non-vision models', () {
      expect(isFreeTierVisionModel('gemini-2.5-flash'), isTrue);
      expect(isFreeTierVisionModel('models/gemini-3-flash-preview'), isTrue);
      expect(isFreeTierVisionModel('gemini-3.5-flash-lite'), isTrue);
      expect(isFreeTierVisionModel('gemini-flash-lite-latest'), isTrue);

      expect(isFreeTierVisionModel('gemini-2.5-pro'), isFalse);
      expect(isFreeTierVisionModel('gemini-1.5-flash'), isFalse);
      expect(isFreeTierVisionModel('gemini-2.0-flash'), isFalse);
      expect(isFreeTierVisionModel('imagen-3.0-generate-002'), isFalse);
      expect(isFreeTierVisionModel('gemini-2.5-flash-tts'), isFalse);
    });

    test('sorts gemini-2.5-flash #1 first and deduplicates models/ prefix', () {
      final sorted = filterAndSortModels(<String>[
        'models/gemini-flash-lite-latest',
        'models/gemini-2.5-pro',
        'models/gemini-3.5-flash-lite',
        'gemini-2.5-flash',
        'models/gemini-2.5-flash',
        'models/gemini-3-flash-preview',
      ]);

      expect(sorted, <String>[
        'gemini-2.5-flash',
        'gemini-3-flash-preview',
        'gemini-3.5-flash-lite',
        'gemini-flash-lite-latest',
      ]);
    });
  });

  group('Gemini Error Classifier', () {
    test('classifies daily quota, rate limit, invalid key, 404, network, transient, and schema errors', () {
      expect(isQuotaError('HTTP 429 RESOURCE_EXHAUSTED quota exceeded'), isTrue);
      expect(
        classifyGeminiError('HTTP 429 RESOURCE_EXHAUSTED requests per day exceeded'),
        GeminiErrorKind.dailyQuota,
      );
      expect(
        classifyGeminiError('HTTP 429 Too Many Requests per minute'),
        GeminiErrorKind.rateLimit,
      );
      expect(isInvalidKeyError('API_KEY_INVALID: API key not valid'), isTrue);
      expect(
        classifyGeminiError('API_KEY_INVALID: API key not valid'),
        GeminiErrorKind.invalidKey,
      );
      expect(isModelNotFoundError('404 model is not found'), isTrue);
      expect(isTransientError('503 Service Unavailable overloaded'), isTrue);
      expect(
        classifyGeminiError('SocketException: Failed host lookup'),
        GeminiErrorKind.network,
      );
      expect(
        isSchemaOrMediaResolutionArgError('INVALID_ARGUMENT: unknown mediaResolution'),
        isTrue,
      );
    });
  });
}
