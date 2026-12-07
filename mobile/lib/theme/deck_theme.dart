import 'package:flutter/material.dart';

/// Dark Neumorphism (Neomorphism) color palette and dual-shadow helpers
/// for the Stream Desk interface.
class DeckTheme {
  DeckTheme._();

  // Dark Neumorphic Base & Shadows
  static const Color chassisBg = Color(0xFF1C1F28);
  static const Color surfaceElevated = Color(0xFF1E222C);
  static const Color keycapBg = Color(0xFF1C1F28);
  static const Color keycapBgTop = Color(0xFF232733);
  static const Color keycapBorder = Color(0xFF2B303E);
  static const Color divider = Color(0xFF262A36);

  static const Color neuLightShadow = Color(0xFF282D3B);
  static const Color neuDarkShadow = Color(0xFF101218);
  static const Color neuConcaveTop = Color(0xFF151820);
  static const Color neuConcaveBottom = Color(0xFF222631);

  // Text hierarchy
  static const Color textPrimary = Color(0xFFF3F6FC);
  static const Color textSecondary = Color(0xFF9BA5B8);
  static const Color textMuted = Color(0xFF6B7588);

  // Hardware & Broadcast Accents
  static const Color liveRed = Color(0xFFFF3B5C);
  static const Color obsCyan = Color(0xFF00D2FF);
  static const Color activeGreen = Color(0xFF00E676);
  static const Color warnAmber = Color(0xFFFFB300);
  static const Color creatorPurple = Color(0xFF8B5CF6);
  static const Color audioBlue = Color(0xFF3B82F6);
  static const Color macroOrange = Color(0xFFFF6D3F);
  static const Color pinkAccent = Color(0xFFEC4899);

  static const List<Color> presetAccents = [
    obsCyan,
    liveRed,
    activeGreen,
    creatorPurple,
    warnAmber,
    audioBlue,
    macroOrange,
    pinkAccent,
  ];

  /// Raised dark neumorphic surface with dual opposing shadows.
  static BoxDecoration neuRaised({
    double radius = 16,
    Color? color,
    Color? borderColor,
    double blur = 12,
    double offset = 5,
  }) {
    final base = color ?? chassisBg;
    return BoxDecoration(
      color: base,
      borderRadius: BorderRadius.circular(radius),
      border: borderColor != null ? Border.all(color: borderColor) : null,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(base, Colors.white, 0.03)!,
          Color.lerp(base, Colors.black, 0.05)!,
        ],
      ),
      boxShadow: [
        BoxShadow(
          color: neuLightShadow.withValues(alpha: 0.72),
          offset: Offset(-offset, -offset),
          blurRadius: blur,
        ),
        BoxShadow(
          color: neuDarkShadow.withValues(alpha: 0.92),
          offset: Offset(offset, offset),
          blurRadius: blur,
        ),
      ],
    );
  }

  /// Recessed / concave dark neumorphic groove for sliders and inputs.
  static BoxDecoration neuConcave({double radius = 12}) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [neuConcaveTop, neuConcaveBottom],
      ),
      border: Border.all(
        color: neuDarkShadow.withValues(alpha: 0.65),
        width: 1,
      ),
    );
  }

  static ThemeData buildTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: chassisBg,
      colorScheme: const ColorScheme.dark(
        primary: obsCyan,
        secondary: creatorPurple,
        surface: surfaceElevated,
        error: liveRed,
      ),
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: chassisBg,
        elevation: 0,
        centerTitle: false,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }
}
