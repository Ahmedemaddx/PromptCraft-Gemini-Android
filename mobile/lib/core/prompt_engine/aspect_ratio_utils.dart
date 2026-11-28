/// Aspect ratio and image orientation utilities (1:1 port of prompt_engine.py).
library;

const List<({String label, double ratio})> _standardRatios =
    <({String label, double ratio})>[
  (label: '1:1', ratio: 1.0),
  (label: '4:5', ratio: 4 / 5),
  (label: '3:4', ratio: 3 / 4),
  (label: '2:3', ratio: 2 / 3),
  (label: '9:16', ratio: 9 / 16),
  (label: '5:4', ratio: 5 / 4),
  (label: '4:3', ratio: 4 / 3),
  (label: '3:2', ratio: 3 / 2),
  (label: '16:9', ratio: 16 / 9),
  (label: '21:9', ratio: 21 / 9),
];

int _gcd(int a, int b) {
  var x = a.abs();
  var y = b.abs();
  while (y != 0) {
    final t = x % y;
    x = y;
    y = t;
  }
  return x == 0 ? 1 : x;
}

String computeAspectRatio(int width, int height) {
  if (width <= 0 || height <= 0) return '1:1';
  final ratio = width / height;
  String? bestLabel;
  var bestDiff = double.infinity;

  for (final item in _standardRatios) {
    final diff = (ratio - item.ratio).abs() / item.ratio;
    if (diff < bestDiff) {
      bestDiff = diff;
      bestLabel = item.label;
    }
  }
  if (bestLabel != null && bestDiff <= 0.055) {
    return bestLabel;
  }

  final g = _gcd(width, height);
  var rw = width ~/ g;
  var rh = height ~/ g;
  if (rw > 32 || rh > 32) {
    if (ratio >= 1) {
      rw = (ratio * 10).round();
      rh = 10;
    } else {
      rw = 10;
      rh = ((1.0 / ratio) * 10).round();
    }
    final g2 = _gcd(rw, rh);
    rw = (rw ~/ g2).clamp(1, 999);
    rh = (rh ~/ g2).clamp(1, 999);
  }
  return '$rw:$rh';
}

String orientationLabel(int width, int height) {
  if (width <= 0 || height <= 0) return 'square';
  final maxDim = width > height ? width : height;
  if ((width - height).abs() / maxDim < 0.06) return 'square';
  return height > width ? 'vertical portrait' : 'horizontal landscape';
}
