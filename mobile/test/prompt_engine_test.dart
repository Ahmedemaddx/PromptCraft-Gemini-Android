import 'package:flutter_test/flutter_test.dart';
import 'package:promptcraft_mobile/core/constants/app_constants.dart';
import 'package:promptcraft_mobile/core/prompt_engine/aspect_ratio_utils.dart';
import 'package:promptcraft_mobile/core/prompt_engine/face_sanitizer.dart';
import 'package:promptcraft_mobile/core/prompt_engine/prompt_engine.dart';

void main() {
  group('Aspect Ratio & Orientation Utils', () {
    test('snaps common dimensions cleanly to standard ratios', () {
      expect(computeAspectRatio(1080, 1920), '9:16');
      expect(computeAspectRatio(1920, 1080), '16:9');
      expect(computeAspectRatio(1024, 1024), '1:1');
      expect(computeAspectRatio(1080, 1350), '4:5');
      expect(orientationLabel(1080, 1920), 'vertical portrait');
      expect(orientationLabel(1920, 1080), 'horizontal landscape');
      expect(orientationLabel(1000, 1020), 'square');
    });
  });

  group('Safe Face-Term Sanitizer', () {
    test('preserves camera & material compounds while stripping face/hair clauses', () {
      const input =
          'Eye-level editorial shot, wearing a mohair coat and cat-eye frame near a watch face, '
          'soft warm smile with blue eyes and curly hair, studio rim lighting';
      final cleaned = sanitizePromptBody(input);

      expect(cleaned.toLowerCase(), contains('eye-level'));
      expect(cleaned.toLowerCase(), contains('mohair'));
      expect(cleaned.toLowerCase(), contains('cat-eye'));
      expect(cleaned.toLowerCase(), contains('watch face'));
      expect(cleaned.toLowerCase(), contains('studio rim lighting'));

      expect(cleaned.toLowerCase(), isNot(contains('smile')));
      expect(cleaned.toLowerCase(), isNot(contains('blue eyes')));
      expect(cleaned.toLowerCase(), isNot(contains('curly hair')));
    });
  });

  group('Prompt Engine Postprocessing (Gemini Exclusive)', () {
    test('extracts JSON from raw and markdown-fenced Gemini responses', () {
      const fenced = '''```json
{"person_count": 1, "prompt_body": "Editorial 85mm studio portrait in tailored wool coat."}
```''';
      final parsed = extractJson(fenced);
      expect(parsed, isNotNull);
      expect(parsed!['person_count'], 1);
      expect(parsed['prompt_body'], contains('tailored wool coat'));
    });

    test('produces clean natural Gemini prose without external platform CLI flags', () {
      const raw =
          '{"person_count": 0, "prompt_body": "Minimalist glass perfume bottle on dark basalt stone in soft window light."}';
      final result = postprocessGeneration(
        rawText: raw,
        mode: PromptMode.exactReplica,
        imgWidth: 1080,
        imgHeight: 1920,
      );
      expect(result, isNot(contains('--ar')));
      expect(result, isNot(contains('--v 7')));
      expect(result, contains('Minimalist glass perfume bottle'));
    });

    test('enforces <= 1026 char budget in compactPose mode', () {
      final longBody = List<String>.filled(
        35,
        'Tailored matte charcoal wool blazer over fine ribbed knit, directional softbox key light at 45 degrees',
      ).join(', ');
      final raw = '{"person_count": 1, "prompt_body": "$longBody"}';
      final result = postprocessGeneration(
        rawText: raw,
        mode: PromptMode.compactPose,
      );
      expect(result.length, lessThanOrEqualTo(moderateCharLimit));
      expect(result, startsWith('Strict 1:1 Facial Identity Lock:'));
    });

    test('builds surgical 2-photo Identity Studio prompt for both transfer modes', () {
      final fullPrompt = buildIdentitySwapAnalysisPrompt(
        transferMode: IdentityTransferMode.fullSceneOutfit,
        extraInstructions: 'Warm golden sunset glow',
        targetW: 1080,
        targetH: 1350,
      );
      expect(fullPrompt, contains('IN-PLACE HEAD & IDENTITY SWAP'));
      expect(fullPrompt, contains('4:5 aspect ratio'));
      expect(fullPrompt, contains('Warm golden sunset glow'));

      final keepOutfit = buildIdentitySwapAnalysisPrompt(
        transferMode: IdentityTransferMode.keepUserOutfit,
      );
      expect(keepOutfit, contains('KEEP USER OUTFIT'));
    });
  });
}
