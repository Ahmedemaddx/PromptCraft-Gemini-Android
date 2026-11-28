/// Complete PromptCraft Prompt Engineering Engine (1:1 port of prompt_engine.py).
library;

import 'dart:convert';

import '../constants/app_constants.dart';
import 'aspect_ratio_utils.dart';
import 'face_sanitizer.dart';

// ===================== Platform Style Guides =====================

const Map<TargetPlatformPreset, String> platformGuides =
    <TargetPlatformPreset, String>{
  TargetPlatformPreset.geminiApp: '''
TARGET GENERATOR: Google Gemini App (Nano Banana / Imagen Native Image Generation).
STYLE RULES FOR GEMINI APP:
- Write rich, cohesive, natural photographic or artistic English prose — NEVER comma-spam buzzword soup like "masterpiece, best quality, trending on artstation, unreal engine".
- Describe physical lighting physics, real fabric texture, natural skin/material micro-detail, spatial depth (foreground, midground, background), and natural camera framing clearly in complete descriptive sentences.
- Mention the image orientation and aspect ratio naturally in prose (e.g., "Vertical 9:16 portrait composition" or "Widescreen 16:9 cinematic frame").
- Do NOT append Midjourney flags (--ar, --v, --s) or Stable Diffusion weight syntax ((word:1.3)).
- If visible text/signs/logos appear in the image, transcribe them verbatim inside double quotes with exact placement and typography style.
''',
  TargetPlatformPreset.midjourney: '''
TARGET GENERATOR: Midjourney v7.
STYLE RULES FOR MIDJOURNEY:
- Write concise, high-impact, vivid visual phrases separated cleanly by commas and short clauses.
- Front-load the subject, action, wardrobe, and core artistic style in the first 30 words.
- Specify lighting, color grading, film stock / lens aesthetics concisely.
- Do NOT include "--ar" or "--v" inside prompt_body (the app appends exact Midjourney parameters automatically).
''',
  TargetPlatformPreset.flux: '''
TARGET GENERATOR: Flux (Flux Pro / Flux Dev).
STYLE RULES FOR FLUX:
- Write natural, highly descriptive, fluent English sentences with strong emphasis on tactile materials, exact spatial relationships (left, right, foreground, background), and realistic light interaction.
- Flux renders typography accurately: transcribe any visible text verbatim in double quotes, specifying font style and surface.
- Avoid quality-tag spam ("8k, masterpiece, ultra detailed"); describe real visual detail instead.
''',
  TargetPlatformPreset.imagen: '''
TARGET GENERATOR: Google Imagen 4 / Whisk.
STYLE RULES FOR IMAGEN 4:
- Write a crystal-clear photographic studio brief covering: Shot type & framing, Subject & Wardrobe, Action/Pose, Environment & Depth, Lighting Setup & Color Palette, Camera Lens & Film Texture.
- Use natural, precise visual language without tag soup or CLI flags.
''',
  TargetPlatformPreset.sdxl: '''
TARGET GENERATOR: Stable Diffusion XL / General Diffusion.
STYLE RULES FOR SDXL:
- Produce well-structured, dense, comma-separated descriptive phrases: subject & pose, wardrobe & materials, setting & background, lighting & atmosphere, camera/lens specs, photographic realism cues.
- Keep tokens clear, concrete, and non-contradictory.
''',
};

// ===================== Mode Core System Prompts =====================

const Map<PromptMode, String> _modeInstructions = <PromptMode, String>{
  PromptMode.exactReplica: '''
You are an elite visual reverse-engineering specialist and master prompt engineer.
GOAL: Write an ultra-detailed, comprehensive image generation prompt that recreates the attached image as an EXACT 1:1 visual replica.

REQUIREMENTS:
1. Complete Subject Fidelity (INCLUDING FACES, HAIR & EXPRESSION):
   - Describe every person in full precision: facial structure, eye color, gaze direction, eyebrows, nose, lips, exact expression, natural skin tone and micro-texture (pores, freckles, subtle highlights), apparent age, and build.
   - Describe hair accurately: exact color, highlights, length, parting, curl/wave texture, and how strands fall.
   - Lock exact pose: head tilt (yaw/pitch/roll), shoulder angle, torso twist, arm/hand/finger placement, posture, and weight distribution.
   - For non-human subjects (products, interiors, landscapes, animals, illustrations, 3D renders), replicate every shape, material, color, texture, and layout with 100% precision.
2. Wardrobe, Objects & Accessories:
   - Specify every garment, fabric weave, drape, folds, seams, patterns, colors, stitching, buttons, jewelry, glasses, and held props.
3. Environment & Spatial Layout:
   - Map exact foreground, midground, and background elements, architecture, props, and exact left/center/right spatial positioning.
   - Transcribe any visible text, logos, or signs verbatim inside double quotes.
4. Lighting, Color & Camera Optics:
   - Specify light sources, direction, key/fill/rim balance, shadow softness, specular reflections, color temperature, and color grading palette.
   - Specify exact camera angle (eye-level, low-angle, high-angle), framing (close-up, medium shot, full-body), estimated focal length (e.g., 35mm, 85mm), depth of field (f-stop), and natural photographic/artistic medium.
''',
  PromptMode.identityLock: '''
You are an elite art director, photographer, and prompt engineer specializing in identity-preserving photo recreation.
GOAL: Recreate the exact pose, wardrobe, styling, lighting, camera angle, and environment of the attached image so the user can attach THEIR OWN reference face photo in the image generator.

REQUIREMENTS:
1. Scene & Atmosphere: Open with an evocative, concrete description of the genre, setting, mood, and framing.
2. Subject Pose & Wardrobe (NO FACE OR HAIR):
   - Refer to subjects as "Person 1" (or "Person 1", "Person 2", etc. if multiple people appear).
   - Describe exact body pose, head orientation/angle (without describing facial features), shoulder/limb angles, hand placement (if holding a smartphone for a mirror selfie, position the phone slightly to the side so the head area remains completely unobstructed), posture, and interaction with objects.
   - Describe wardrobe exhaustively: garment cut, fabric weave, color, fit, folds, textures, footwear, and non-facial accessories (watches, bags, rings, necklaces). Exclude sunglasses, masks, or hats that hide the head unless explicitly requested by the user.
3. Environment, Lighting, Color & Camera:
   - Describe background/set elements, spatial layout, dominant & accent color palette, exact lighting setup (direction, quality, softness, rim/fill), composition, framing, and estimated camera lens/aperture (e.g., 85mm lens, f/2.8 shallow depth of field).
4. ABSOLUTE NON-NEGOTIABLE RULE — NO FACE OR HAIR:
   - Do NOT describe facial features, eyes, eyebrows, nose, lips, mouth, smile, expression, beard, mustache, chin, jawline, cheeks, forehead, freckles, wrinkles, sunglasses, or hair/hairstyle/hair color/hairline whatsoever.
   - Leave identity above the collar completely open so the user's attached reference photo supplies 100% of the exact head, face, and hair seamlessly.
''',
  PromptMode.compactPose: '''
You are a vision prompt engineer creating a compact, ultra-dense, token-efficient English prompt (under 900 characters).
GOAL: Lock exact pose, wardrobe, lighting, environment, and camera geometry concisely.

REQUIREMENTS:
- Refer to people as "Person 1", "Person 2", etc.
- Priority order: Exact pose & camera geometry -> Wardrobe & fabrics -> Lighting setup -> Environment/background -> Color grade & natural texture.
- Encode camera geometry succinctly (framing, camera height, estimated focal length, depth of field, angle).
- ABSOLUTE RULE: DO NOT describe any facial features, expressions, or hair/hairstyle whatsoever.
- Keep natural, lifelike, non-plastic textures. Target <= 880 characters for prompt_body.
''',
  PromptMode.forensicDetailed: '''
You are a forensic visual analyst and CGI technical director producing objective, hyper-specific studio reconstruction specs.
GOAL: Reverse-engineer the image with technical precision.

REQUIREMENTS:
- Refer to people as "Person 1", "Person 2", etc.
- Cover in exact structured order:
  Scene & Mood Overview; Pose & Camera Lock (body orientation, limb angles, camera height/distance/focal length/DOF/framing); Material Science & Wardrobe (exact fabrics, weave, optical reflectance, fit); Accessories (non-facial); Background & Set Design; Photometric Lighting (key/fill/rim direction, hardness, Kelvin CCT, contrast ratio); Optics & Composition; Color Grading & Natural Texture.
- ABSOLUTE NON-NEGOTIABLE RULE: NO FACE OR HAIR. Never mention eyes, nose, lips, mouth, smile, expression, beard, mustache, jaw, cheeks, forehead, freckles, wrinkles, or hair/hairstyle/hairline. Above the neck: only head tilt/angle.
- Keep output crisp, realistic, and <= 320 words.
''',
};

// ===================== System Instruction Builder =====================

({String systemPrompt, double temperature}) buildSystemInstruction({
  required PromptMode mode,
  required TargetPlatformPreset platform,
  String customInstructions = '',
  int imgWidth = 0,
  int imgHeight = 0,
}) {
  final core = (_modeInstructions[mode] ?? _modeInstructions[PromptMode.exactReplica]!).trim();
  final platGuide = (platformGuides[platform] ?? platformGuides[TargetPlatformPreset.geminiApp]!).trim();

  final temperature = switch (mode) {
    PromptMode.exactReplica => 0.15,
    PromptMode.identityLock => 0.15,
    PromptMode.compactPose => 0.20,
    PromptMode.forensicDetailed => 0.05,
  };

  final sections = <String>[core, platGuide];

  if (imgWidth > 0 && imgHeight > 0) {
    final ar = computeAspectRatio(imgWidth, imgHeight);
    final orient = orientationLabel(imgWidth, imgHeight);
    sections.add(
      'SOURCE IMAGE METADATA:\n'
      '- Dimensions: ${imgWidth}x$imgHeight px\n'
      '- Orientation: $orient ($ar aspect ratio)',
    );
  }

  final customClean = customInstructions.trim();
  if (customClean.isNotEmpty) {
    sections.add(
      'USER CUSTOM MODIFICATION REQUEST (HIGH PRIORITY):\n'
      'The user explicitly requested the following changes/additions (may be written in Arabic or English): '
      '"""$customClean"""\n'
      '- Seamlessly integrate these requested modifications into the generated English prompt while keeping '
      'all other unmodified visual aspects of the source image accurate and consistent.',
    );
  }

  sections.add(
    'OUTPUT FORMAT (STRICT JSON OBJECT ONLY — NO MARKDOWN WRAPPER):\n'
    'Return a single valid JSON object with exactly two keys:\n'
    '- "person_count": Integer count of human subjects clearly visible in the image (0 if none).\n'
    '- "prompt_body": String containing the complete ready-to-paste English prompt.',
  );

  return (systemPrompt: sections.join('\n\n'), temperature: temperature);
}

// ===================== Compacting & Formatting Helpers =====================

final List<({RegExp pattern, String replacement})> _compactReplacements =
    <({RegExp pattern, String replacement})>[
  (pattern: RegExp(r'\bUltra[- ]?realistic\b', caseSensitive: false), replacement: 'ultra-realistic'),
  (
    pattern: RegExp(r'\bnatural(?:\s+and)?\s+lifelike(?:\s+textures)?\b', caseSensitive: false),
    replacement: 'natural, non-plastic textures',
  ),
  (pattern: RegExp(r'\bdepth of field\b', caseSensitive: false), replacement: 'DoF'),
  (pattern: RegExp(r'\bcolor temperature\b', caseSensitive: false), replacement: 'CCT'),
  (pattern: RegExp(r'\bcentimeter(s)?\b', caseSensitive: false), replacement: 'cm'),
  (pattern: RegExp(r'\bmillimeter(s)?\b', caseSensitive: false), replacement: 'mm'),
  (pattern: RegExp(r'\bdegrees?\b', caseSensitive: false), replacement: '°'),
  (pattern: RegExp(r'\bapproximately\b', caseSensitive: false), replacement: '~'),
  (pattern: RegExp(r'\baround\b', caseSensitive: false), replacement: '~'),
  (pattern: RegExp(r'\s*\(\s*\)'), replacement: ''),
];

final RegExp _fillerWords = RegExp(
  r'\b(very|extremely|highly|really|truly|clearly|strongly|precisely|perfectly)\b',
  caseSensitive: false,
);

String compactText(String text) {
  var t = text.replaceAll(_fillerWords, '');
  for (final r in _compactReplacements) {
    t = t.replaceAll(r.pattern, r.replacement);
  }
  t = t.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  t = t.replaceAll('. ', '; ');
  t = t.replaceAll(RegExp(r';{2,}'), ';');
  return t;
}

String smartTrimToLimit(
  String preface,
  String body, {
  int limit = moderateCharLimit,
  String sep = ' ',
}) {
  final reserved = preface.length + sep.length;
  final allowed = (limit - reserved).clamp(0, limit);
  var compacted = compactText(body);

  if (compacted.length > allowed) {
    final slice = compacted.substring(0, allowed);
    final candidates = <int>[
      slice.lastIndexOf('; '),
      slice.lastIndexOf('. '),
      slice.lastIndexOf(', '),
    ];
    candidates.sort();
    var pos = candidates.last;
    if (pos < 0 || pos < allowed * 0.6) {
      pos = allowed;
    }
    compacted = compacted
        .substring(0, pos)
        .replaceAll(RegExp(r'[ ;,.\n]+$'), '');
  }
  return '$preface$sep$compacted'.trim();
}

Map<String, dynamic>? extractJson(String text) {
  if (text.trim().isEmpty) return null;
  final stripped = text.trim();

  try {
    final parsed = jsonDecode(stripped);
    if (parsed is Map<String, dynamic>) return parsed;
  } catch (_) {}

  final fenced = RegExp(r'```(?:json)?\s*(\{[\s\S]*?\})\s*```').firstMatch(stripped);
  if (fenced != null) {
    try {
      final parsed = jsonDecode(fenced.group(1)!);
      if (parsed is Map<String, dynamic>) return parsed;
    } catch (_) {}
  }

  final rawObj = RegExp(r'\{[\s\S]*\}').firstMatch(stripped);
  if (rawObj != null) {
    try {
      final parsed = jsonDecode(rawObj.group(0)!);
      if (parsed is Map<String, dynamic>) return parsed;
    } catch (_) {}
  }

  return null;
}

String prefaceForPersonCount(
  int n, {
  TargetPlatformPreset platform = TargetPlatformPreset.geminiApp,
}) {
  if (n > 0) {
    final base = platform == TargetPlatformPreset.geminiApp
        ? 'Strict 1:1 Facial Identity Lock: Use the person in my attached reference photo as the sole, '
            'unaltered identity anchor and preserve 100% of their exact facial bone structure, head shape, '
            'eye shape and spacing, eyebrows, nose bridge and tip, lips, cheek contours, jawline, chin, '
            'natural skin tone and unretouched pore texture, hair, and facial-hair state — with zero face '
            'reshaping, zero beauty filter, zero plastic smoothing, and zero facial modification'
        : 'Use the attached photo as the sole visual reference and preserve exact '
            'facial features, hair, skin tone, and body proportions without any facial modification';
    if (n == 1) return '$base.';
    if (n == 2) return '$base for both individuals (Person 1 and Person 2).';
    final peopleList = List<String>.generate(n, (i) => 'Person ${i + 1}').join(', ');
    return '$base for all $n individuals ($peopleList).';
  }
  return 'Use the attached image as the sole visual reference.';
}

String postprocessGeneration({
  required String rawText,
  required PromptMode mode,
  required TargetPlatformPreset platform,
  int imgWidth = 0,
  int imgHeight = 0,
}) {
  final data = extractJson(rawText);
  String bodyRaw;
  int personCount;

  if (data != null && data['prompt_body'] is String) {
    bodyRaw = (data['prompt_body'] as String).trim();
    final pc = data['person_count'];
    personCount = pc is int ? pc : int.tryParse('$pc') ?? 0;
  } else {
    bodyRaw = rawText.trim();
    personCount = 0;
  }

  String finalPrompt;
  if (mode == PromptMode.exactReplica) {
    finalPrompt = bodyRaw;
  } else {
    final body = sanitizePromptBody(bodyRaw);
    final preface = prefaceForPersonCount(personCount, platform: platform);

    if (mode == PromptMode.compactPose) {
      final sep = personCount > 0 ? ' ' : '\n\n';
      final candidate = '$preface$sep$body'.trim();
      if (candidate.length > moderateCharLimit) {
        finalPrompt = smartTrimToLimit(
          preface,
          body,
          limit: moderateCharLimit,
          sep: sep,
        );
      } else {
        finalPrompt = candidate;
      }
    } else {
      finalPrompt = '$preface\n\n$body'.trim();
    }
  }

  if (platform == TargetPlatformPreset.midjourney) {
    finalPrompt = finalPrompt
        .replaceAll(RegExp(r'\s+--(?:ar|v|no)\s+[^\n]+$'), '')
        .trim();
    final ar = (imgWidth > 0 && imgHeight > 0)
        ? computeAspectRatio(imgWidth, imgHeight)
        : '';
    final flags = <String>[
      if (ar.isNotEmpty) '--ar $ar',
      '--v 7',
    ];
    finalPrompt = '$finalPrompt ${flags.join(' ')}'.trim();
  }

  return finalPrompt.trim();
}

// ===================== Prompt Refinement Instructions =====================

const Map<RefineAction, String> _refineActions = <RefineAction, String>{
  RefineAction.expand:
      'Expand and enrich this image generation prompt with richer photographic detail: '
      'fabric textures, subtle lighting interaction, depth, lens optics, and color grading. '
      'Preserve the exact subject, pose, and any identity-lock instructions. '
      'Return ONLY the upgraded English prompt text with no commentary.',
  RefineAction.shorten:
      'Condense this image generation prompt to be crisp, punchy, and token-efficient (under 140 words) '
      'while preserving every essential visual detail (subject, pose, outfit, setting, lighting, camera). '
      'Preserve any identity-lock opening sentence. '
      'Return ONLY the tightened English prompt text with no commentary.',
  RefineAction.gemini:
      'Rewrite and optimize this prompt specifically for Google Gemini App (Nano Banana / Imagen) image generation: '
      'convert any comma-spam tags or Midjourney flags (--ar, --v, --s) or SDXL weights into fluent, vivid, '
      'natural photographic English prose with clear lighting, spatial depth, and realistic materials. '
      'Return ONLY the optimized English prompt text with no commentary.',
  RefineAction.arabic:
      'Translate this image generation prompt accurately into clear, natural Arabic while keeping technical '
      'photography terms understandable. Return ONLY the Arabic translation with no commentary.',
};

String buildRefinePrompt(RefineAction action, String currentPrompt) {
  final instruction = _refineActions[action] ?? _refineActions[RefineAction.gemini]!;
  return '$instruction\n\nPROMPT:\n$currentPrompt';
}

// ===================== Dual-Image Surgical Identity Replacement Engine =====================

String buildIdentitySwapAnalysisPrompt({
  required IdentityTransferMode transferMode,
  String extraInstructions = '',
  int targetW = 0,
  int targetH = 0,
}) {
  final ar = (targetW > 0 && targetH > 0) ? computeAspectRatio(targetW, targetH) : '';
  final orient = (targetW > 0 && targetH > 0) ? orientationLabel(targetW, targetH) : '';
  final metaBlock = ar.isNotEmpty
      ? '\nTARGET BASE PHOTO GEOMETRY: ${targetW}x$targetH px, $orient ($ar aspect ratio).'
      : '';

  final editScopeRule = transferMode == IdentityTransferMode.keepUserOutfit
      ? 'EDIT SCOPE RULE (KEEP USER OUTFIT): Keep Image 2\'s exact background, framing, body posture, hands, '
          'held objects, and lighting completely unchanged, while replacing BOTH the person\'s head/face/hair/neck '
          'AND their clothing with the exact person and exact outfit from Image 1 (adapting fabric folds and '
          'lighting naturally to Image 2\'s pose and scene).'
      : 'EDIT SCOPE RULE (IN-PLACE HEAD & IDENTITY SWAP — DO NOT REDRAW THE SCENE FROM SCRATCH!): '
          'Use Image 2 directly as the exact base photograph to edit. Keep Image 2\'s entire background, framing, '
          'body posture, clothing/suit/sweater, hands, and held objects 100% intact and unchanged — do NOT '
          'regenerate or redesign the room or outfit from scratch. Replace ONLY the entire head, face, hair, '
          'ears, and exposed neck from the shirt/sweater collar up with the exact, unaltered real person from Image 1.';

  final extraClean = extraInstructions.trim();
  final extraBlock = extraClean.isNotEmpty
      ? '\nUSER EXTRA CUSTOM MODIFICATION (HIGH PRIORITY — may be in Arabic or English):\n'
          '"""$extraClean"""\n'
          'Apply this exact modification cleanly while keeping 100% unaltered facial identity from Image 1.'
      : '';

  return '''
You are an elite biometric identity-preservation specialist and Nano Banana / Google Gemini App photo-editing prompt engineer.

CONTEXT:
The user will attach TWO photos inside Google Gemini App along with the English prompt you write:
- IMAGE 1 (Identity Reference Photo) = THE USER (the real person whose EXACT unaltered head, face, hair, and facial features MUST appear with 100% biometric accuracy).
- IMAGE 2 (Target Base Photo) = THE TARGET PHOTO TO EDIT (whose exact scene, body posture, framing, lighting, and outfit/props are preserved).

WHY STANDARD PROMPTS FAIL IN GEMINI APP (YOU MUST PREVENT ALL 6 FAILURES):
1. **AMBIGUOUS PHOTO ANCHORS**: Never describe Image 1 and Image 2 with similar phrases (e.g. if both wear dark jackets, "man in black jacket" matches BOTH!). Identify EACH photo using BOTH its unique clothing detail AND its unique background/props (e.g., "the clean-shaven man in a white-buttoned black jacket in front of grey bathroom tiles" vs "the bearded man in dark sunglasses and a formal black suit holding red roses beside a tall green plant").
2. **FULL-SCENE RE-GENERATION DRIFT**: Describing all background props and outfits as a new generation causes Gemini App to synthesize a brand-new full-body image from scratch, shrinking face resolution and changing the person into a stranger! Follow EDIT SCOPE RULE strictly so Gemini edits Image 2 in-place and focuses 100% of its fidelity on the head and face.
3. **PIXEL-EXACT 1:1 PROPORTION LOCK (NO EXAGGERATING SIZE ADJECTIVES!)**:
   - WARNING: Never use subjective or exaggerating size adjectives on facial features like "broad nose", "large nose", "full thick lips", or "heavy jaw" — those words cause Gemini App to caricature/distort the features away from Image 1's actual pixels!
   - Instead, command Gemini to copy the **exact 1:1 pixel geometry and proportions directly from Image 1 without text re-interpretation**, explicitly locking every landmark's exact pixel fidelity: exact skull and head shape, exact forehead height, exact hairstyle/hairline/wave pattern/side taper (stated neutrally and accurately), exact eyebrow shape/density/spacing, exact eye shape/eyelid folds/inter-pupil spacing, exact nose bridge angle/nostril width/tip contour, exact upper and lower lip contour and mouth width, exact cheek structure and natural dimple/smile creases (if visible in Image 1), exact jawline angle and chin contour, ear shape, natural skin tone, and **exact categorical facial-hair state** (e.g., if Image 1 is clean-shaven, explicitly lock "100% clean-shaven smooth jawline, chin, and upper lip with zero beard, mustache, or stubble").
4. **SKULL / JAW / BEARD BLEED-THROUGH & OCCLUSIONS FROM IMAGE 2**:
   - Replace the ENTIRE head from the collar up (full skull outline, jawline, chin, ears, hair, and neck) — NEVER paste eyes/nose inside Image 2's jaw or hairline!
   - Inspect Image 2 and explicitly name EVERY head/face trait in Image 2 that must be 100% erased (original face, head shape, beard/mustache/stubble, original hair, sunglasses/glasses, cap/hat unless user requested keeping glasses/hat).
   - If Image 2 has a smartphone or hand partially overlapping the face/jaw, instruct Gemini to keep the natural selfie hand pose while positioning the phone slightly clear of the face so 100% of Image 1's eyes, nose, mouth, and jawline are clearly visible and unobstructed.
5. **EXPRESSION WARPING & AI BEAUTIFICATION**:
   - NEVER tell Gemini to copy Image 2's smile, open teeth, or facial expression! Keep Image 1's authentic facial muscle structure and natural relaxed closed-lip/subtle expression while seating the head at a natural 3D angle on the neck.
   - Explicitly ban AI face reshaping, jaw/nose slimming, symmetry correction, beauty filters, and plastic skin smoothing — preserve every natural asymmetry, eyelid fold, cheek crease, and unretouched skin pore from Image 1.
6. **ANTI-"PASTED-ON" PHOTOMETRIC RELIGHTING (WITHOUT BLURRING THE FACE)**:
   - Keep 100% of Image 1's facial features crisp and sharp (NEVER blur or smear the face with haze!), while stripping ONLY Image 1's original lighting/color cast (name it specifically, e.g., cool white bathroom light) and re-illuminating the head, hair, and neck with Image 2's exact light direction, warmth/Kelvin color temperature, soft contact shadows under the chin and jaw onto the neck and collar, unified face-to-neck-to-hands skin warmth, and matching exposure/grain so it looks 100% genuine and unedited.

$editScopeRule$metaBlock$extraBlock

EXACT 3-PARAGRAPH STRUCTURE FOR "final_prompt" (FRONT-LOAD IMAGE 1 FIRST FOR MAXIMUM ATTENTION WEIGHT!):
- **Paragraph 1 (Front-Loaded 1:1 Identity Lock + In-Place Base Edit on Image 2)**:
  MUST open with Image 1 FIRST in the opening clause:
  "Strict 1:1 Facial Identity Lock (In-Place Photo Edit): Use Image 1 ([unambiguous clothing + background anchor of Image 1]) as the SOLE, unchangeable 1:1 facial and head identity source, and edit Image 2 ([unambiguous outfit + background anchor of Image 2]) directly in-place by replacing ONLY the person's entire head, face, hair, ears, and neck from the collar up with the exact, unaltered real person from Image 1 while keeping Image 2's entire background, framing, body posture, [clothing/hands/held props per EDIT SCOPE RULE] 100% intact and unchanged."
  Immediately follow by locking 1:1 pixel-proportion fidelity directly to Image 1 across every anatomical landmark (exact cranial/head shape, forehead, exact hairstyle/hairline/side taper, eyebrow shape and spacing, exact eye shape, eyelid folds, and inter-pupil distance, exact nose bridge profile and tip contour, exact lip contour and mouth width, cheek structure and natural dimple/smile creases if present, exact jawline angle and chin shape, natural skin tone, and exact clean-shaven/facial-hair state — WITHOUT exaggerating size words like "broad nose" or "full lips").
- **Paragraph 2 (100% Purge of Image 2 Head Traits + Unobstructed Face + Anti-Morphing/Anti-Beautification Lock)**:
  Explicitly erase 100% of Image 2's original head outline, face, jaw, hair, and specific accessories/facial hair (beard, mustache, sunglasses, hat/cap) with zero blending or averaging between the two people. Ensure any phone/hand does not cover the eyes, nose, or mouth. Forbid copying Image 2's smile/teeth/expression (keep Image 1's authentic natural facial structure seated organically on the neck), and enforce ZERO face reshaping, ZERO slimming, ZERO symmetry correction, ZERO beauty filter, and ZERO plastic skin smoothing so every natural asymmetry and skin pore matches Image 1 unmistakably.
- **Paragraph 3 (Seamless Photometric Relighting & Neck Continuity — Zero Cutout Look)**:
  Without altering a single facial feature or softening facial clarity, strip Image 1's original [specific lighting/color cast] and relight the head, hair, and neck with Image 2's exact [specific light direction, color warmth, and ambient reflections]. Cast natural shadows under the chin and jaw onto the collar, unify skin tone warmth seamlessly across face, neck, and hands, and match Image 2's exposure, contrast, and subtle natural grain so the final photograph looks 100% authentic and unedited with zero pasted-on seams.

OUTPUT FORMAT (STRICT JSON OBJECT ONLY — NO MARKDOWN FENCES):
Return a single valid JSON object with exactly two keys:
1. "identity_lock_notes": Concise 1-2 sentence audit confirming the unambiguous anchors, locked biometric landmarks from Image 1, and purged traits from Image 2.
2. "final_prompt": The complete 3-paragraph master English prompt (separated by blank lines `\\n\\n`) ready to paste into Google Gemini App with both photos attached.
'''
      .trim();
}
