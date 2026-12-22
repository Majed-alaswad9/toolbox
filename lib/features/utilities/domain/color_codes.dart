import 'package:flutter/painting.dart';

/// Text forms of a color, all taken from its 8-bit channels so they agree.
extension ColorCodes on Color {
  int get _rgb => toARGB32() & 0xffffff;
  int get red8 => _rgb >> 16;
  int get green8 => _rgb >> 8 & 0xff;
  int get blue8 => _rgb & 0xff;

  String get hex => '#${_rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  String get rgb => 'rgb($red8, $green8, $blue8)';

  /// Rounded to whole numbers, as in most editors. Pasting it back can land
  /// a step away from the original.
  String get hsl {
    final color = HSLColor.fromColor(Color(0xff000000 | _rgb));
    final hue = color.hue.round() % 360;
    final saturation = (color.saturation * 100).round();
    final lightness = (color.lightness * 100).round();
    return 'hsl($hue, $saturation%, $lightness%)';
  }

  /// The contrast ratio of WCAG 2.2 against [other], from 1 to 21.
  double contrast(Color other) {
    final a = computeLuminance(), b = other.computeLuminance();
    return a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
  }
}

final _hex = RegExp(r'^#?([0-9a-f]{3}|[0-9a-f]{6})$');
final _function = RegExp(
  r'^(rgb|hsl)\(\s*(\d{1,3})(?:deg)?\s*[,\s]\s*(\d{1,3})(%?)\s*[,\s]\s*'
  r'(\d{1,3})(%?)\s*\)$',
);

/// Reads `#RGB`, `#RRGGBB`, `rgb(r, g, b)` or `hsl(h, s%, l%)`. Null for
/// anything else, transparency included.
Color? parseColor(String input) {
  final text = _latinDigits(input.trim().toLowerCase());
  if (_hex.firstMatch(text) case final match?) {
    var digits = match[1]!;
    if (digits.length == 3) {
      digits = digits.split('').map((digit) => digit * 2).join();
    }
    return Color(0xff000000 | int.parse(digits, radix: 16));
  }
  final match = _function.firstMatch(text.replaceAll('،', ','));
  if (match == null) return null;
  final a = int.parse(match[2]!), b = int.parse(match[3]!);
  final c = int.parse(match[5]!);
  final percent = match[4]!.isNotEmpty;
  if (percent != match[6]!.isNotEmpty) return null;
  if (match[1] == 'rgb') {
    if (percent || a > 255 || b > 255 || c > 255) return null;
    return Color(0xff000000 | a << 16 | b << 8 | c);
  }
  if (!percent || a > 360 || b > 100 || c > 100) return null;
  final color = HSLColor.fromAHSL(1, a % 360, b / 100, c / 100).toColor();
  return Color(color.toARGB32());
}

String _latinDigits(String text) => String.fromCharCodes([
  for (final code in text.codeUnits)
    if (code >= 0x660 && code <= 0x669)
      code - 0x660 + 0x30
    else if (code >= 0x6f0 && code <= 0x6f9)
      code - 0x6f0 + 0x30
    else
      code,
]);
