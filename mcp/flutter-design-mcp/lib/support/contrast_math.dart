import 'dart:math' as math;

/// WCAG 2.1 contrast math. Pure functions, no dependencies.
///
/// All inputs are 24-bit RGB integers (`0xRRGGBB`). Higher-bit alpha channels
/// are ignored — contrast is computed against the opaque foreground/background
/// pair the renderer is going to composite onto the screen.
double relativeLuminance(int rgb) {
  final r = (rgb >> 16) & 0xFF;
  final g = (rgb >> 8) & 0xFF;
  final b = rgb & 0xFF;
  return 0.2126 * _channel(r) + 0.7152 * _channel(g) + 0.0722 * _channel(b);
}

/// WCAG 2.1 contrast ratio for two 24-bit RGB ints. Always in the range [1, 21].
double ratio(int a, int b) {
  final la = relativeLuminance(a);
  final lb = relativeLuminance(b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

/// Convenience for hex strings — accepts `'#RRGGBB'`, `'RRGGBB'`,
/// `'#AARRGGBB'`, or `'AARRGGBB'`. Alpha is dropped.
double ratioHex(String aHex, String bHex) =>
    ratio(_parseHex(aHex), _parseHex(bHex));

double _channel(int v) {
  final s = v / 255.0;
  return s <= 0.03928
      ? s / 12.92
      : math.pow((s + 0.055) / 1.055, 2.4) as double;
}

int _parseHex(String hex) {
  var s = hex.startsWith('#') ? hex.substring(1) : hex;
  if (s.length == 8) s = s.substring(2);
  if (s.length != 6) {
    throw ArgumentError.value(hex, 'hex', 'expected #RRGGBB or #AARRGGBB');
  }
  final v = int.tryParse(s, radix: 16);
  if (v == null) {
    throw ArgumentError.value(hex, 'hex', 'not a valid hex color');
  }
  return v;
}
