import 'package:flutter/material.dart';

/// Neon palette, ported 1:1 from the original CSS variables.
class Neon {
  Neon._();

  static const cyan = Color(0xFF00FFF5);
  static const pink = Color(0xFFFF00A8);
  static const purple = Color(0xFFBF00FF);
  static const green = Color(0xFF00FF88);
  static const yellow = Color(0xFFFFE600);
  static const bgDark = Color(0xFF050510);
  static const bgCard = Color(0xFF0D0D25);

  static final borderDim = cyan.withValues(alpha: 0.15);
  static final textDim = cyan.withValues(alpha: 0.5);

  static const fontDisplay = 'Orbitron';
  static const fontMono = 'ShareTechMono';

  /// Soft multi-layer glow, like the CSS `box-shadow` stacks.
  static List<BoxShadow> glow(Color color, {double strength = 1}) => [
        BoxShadow(color: color.withValues(alpha: 0.55 * strength), blurRadius: 10),
        BoxShadow(color: color.withValues(alpha: 0.30 * strength), blurRadius: 24),
        BoxShadow(color: color.withValues(alpha: 0.18 * strength), blurRadius: 44),
      ];

  static List<Shadow> textGlow(Color color) => [
        Shadow(color: color, blurRadius: 8),
        Shadow(color: color.withValues(alpha: 0.6), blurRadius: 20),
      ];

  static TextStyle display({
    double size = 12,
    FontWeight weight = FontWeight.w700,
    Color? color,
    double letterSpacing = 3,
    List<Shadow>? shadows,
  }) =>
      TextStyle(
        fontFamily: fontDisplay,
        fontSize: size,
        fontWeight: weight,
        fontVariations: [FontVariation('wght', weight.value.toDouble())],
        color: color ?? cyan,
        letterSpacing: letterSpacing,
        shadows: shadows,
      );

  static TextStyle mono({
    double size = 14,
    Color? color,
    double height = 1.6,
    double letterSpacing = 0,
    List<Shadow>? shadows,
  }) =>
      TextStyle(
        fontFamily: fontMono,
        fontSize: size,
        color: color ?? cyan,
        height: height,
        letterSpacing: letterSpacing,
        shadows: shadows,
      );
}

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Neon.bgDark,
    colorScheme: const ColorScheme.dark(
      primary: Neon.cyan,
      secondary: Neon.pink,
      surface: Neon.bgCard,
    ),
    fontFamily: Neon.fontMono,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: Neon.cyan,
      selectionColor: Neon.cyan.withValues(alpha: 0.25),
      selectionHandleColor: Neon.cyan,
    ),
  );
}

/// Turns the dark neon UI into a light one: invert + rotate hue by 180 degrees
/// keeps the colours' hues but flips their lightness. Applying it twice gives
/// back the original, which is used to keep QR codes scannable.
const ColorFilter lightFilter = ColorFilter.matrix(<double>[
  0.574, -1.430, -0.144, 0, 255, //
  -0.426, -0.430, -0.144, 0, 255, //
  -0.426, -1.430, 0.856, 0, 255, //
  0, 0, 0, 1, 0,
]);
