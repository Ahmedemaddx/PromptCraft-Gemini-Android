/// Safe Face-Term Sanitizer (1:1 port of prompt_engine.py).
/// Removes accidental facial/hair descriptions without corrupting camera or material terms.
library;

const List<String> _safeCompounds = <String>[
  'eye-level',
  'eye level',
  "bird's-eye",
  'birds-eye',
  "bird's eye",
  "worm's-eye",
  'worms-eye',
  "worm's eye",
  'fish-eye',
  'fisheye',
  'cat-eye',
  'cat eye',
  "bull's-eye",
  'eye-catching',
  'watch face',
  'clock face',
  'cliff face',
  'rock face',
  'building facade',
  'surface',
  'facing',
  'mohair',
  'horsehair',
  'hairline crack',
  'hairline stripe',
  'artistic expression',
  'creative expression',
  'architectural expression',
];

const List<String> _forbiddenFaceTerms = <String>[
  'facial hair',
  'facial features',
  'facial expression',
  'eyelashes',
  'eyelash',
  'eyebrows',
  'eyebrow',
  'hairstyle',
  'haircut',
  'hairline',
  'moustache',
  'mustache',
  'freckles',
  'freckle',
  'wrinkles',
  'wrinkle',
  'dimples',
  'dimple',
  'jawline',
  'forehead',
  'stubble',
  'cheeks',
  'cheek',
  'pupils',
  'pupil',
  'smile',
  'smiling',
  'frown',
  'frowning',
  'beard',
  'bearded',
  'facial',
  'mouth',
  'nose',
  'lips',
  'lip',
  'eyes',
  'eye',
  'iris',
  'chin',
  'jaw',
  'face',
  'faces',
  'hair',
  'expression',
];

final RegExp _termRegex = RegExp(
  r'\b(?:' + _forbiddenFaceTerms.map(RegExp.escape).join('|') + r')\b',
  caseSensitive: false,
);

final RegExp _withTermRegex = RegExp(
  r'\bwith\s+[^,;\.]*?' + _termRegex.pattern + r'[^,;\.]*',
  caseSensitive: false,
);

String sanitizePromptBody(String text) {
  if (text.isEmpty) return '';

  final placeholders = <String, String>{};
  var protected = text;

  for (var idx = 0; idx < _safeCompounds.length; idx++) {
    final phrase = _safeCompounds[idx];
    final pattern = RegExp(RegExp.escape(phrase), caseSensitive: false);
    protected = protected.replaceAllMapped(pattern, (match) {
      final token = '__SAFEPHRASE_${idx}_${placeholders.length}__';
      placeholders[token] = match.group(0)!;
      return token;
    });
  }

  final linesOut = <String>[];
  for (final line in protected.split('\n')) {
    if (line.trim().isEmpty) {
      linesOut.add('');
      continue;
    }
    if (line.toLowerCase().contains('avoid describing facial')) {
      linesOut.add(line);
      continue;
    }

    // Split keeping delimiters ',' and ';'
    final chunks = <String>[];
    final delims = <String>[];
    var start = 0;
    for (final m in RegExp(r'[,;]').allMatches(line)) {
      chunks.add(line.substring(start, m.start));
      delims.add(m.group(0)!);
      start = m.end;
    }
    chunks.add(line.substring(start));
    delims.add('');

    final kept = <String>[];
    for (var i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final delim = delims[i];
      if (!_termRegex.hasMatch(chunk)) {
        kept.add('$chunk$delim');
      } else if (chunk.contains(':')) {
        final colonIdx = chunk.indexOf(':');
        final prefix = chunk.substring(0, colonIdx);
        final rest = chunk.substring(colonIdx + 1);
        if (!_termRegex.hasMatch(prefix)) {
          final sub = rest.replaceAll(_withTermRegex, '');
          if (!_termRegex.hasMatch(sub) && sub.trim().isNotEmpty) {
            kept.add('$prefix: ${sub.trim()}$delim');
          }
        }
      }
    }

    var cleanedLine = kept.join('');
    cleanedLine = cleanedLine.replaceAll(RegExp(r'\s{2,}'), ' ');
    cleanedLine = cleanedLine.replaceAllMapped(
      RegExp(r'\s*([,;:])\s*'),
      (m) => '${m.group(1)} ',
    );
    cleanedLine = cleanedLine.replaceAll(RegExp(r'(?:[,;]\s*){2,}'), ', ');
    cleanedLine = cleanedLine.replaceAll(RegExp(r'\s*\.\s*\.'), '.');
    cleanedLine = cleanedLine.replaceAll(RegExp(r'^[ ,;]+|[ ,;]+$'), '');
    if (cleanedLine.isNotEmpty) {
      linesOut.add(cleanedLine);
    }
  }

  var result = linesOut.join('\n').trim();
  placeholders.forEach((token, original) {
    result = result.replaceAll(token, original);
  });

  result = result.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return result.trim();
}
