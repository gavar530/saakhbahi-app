import 'package:flutter/material.dart';

/// Semantic color tokens for SaakhBahi.
/// Always pair colors with icons and labels for color-blind accessibility.
class SaakhColors {
  // Deep Blue-Green Gradient (Dark Mode)
  static const Color darkBgStart = Color(0xFF071526);
  static const Color darkBgMid = Color(0xFF0B2D39);
  static const Color darkBgEnd = Color(0xFF0E4A47);

  // Light Mode Clean Teal-Slate Gradient
  static const Color lightBgStart = Color(0xFFEBF5F5);
  static const Color lightBgMid = Color(0xFFF3F9FA);
  static const Color lightBgEnd = Color(0xFFE3F2F0);

  // Semantic Accounting Colors
  static const Color receiveGreen = Color(0xFF22C55E);
  static const Color receiveGreenDark = Color(0xFF15803D);
  static const Color giveOrange = Color(0xFFF97316);
  static const Color giveOrangeDark = Color(0xFFC2410C);

  static const Color accentTeal = Color(0xFF2DD4BF);
  static const Color accentTealDark = Color(0xFF0F766E);
  static const Color dangerRed = Color(0xFFEF4444);
}

class AppTheme {
  static ThemeData darkTheme() {
    const scheme = ColorScheme.dark(
      primary: SaakhColors.accentTeal,
      secondary: SaakhColors.receiveGreen,
      tertiary: SaakhColors.giveOrange,
      surface: Color(0xFF0F2537),
      error: SaakhColors.dangerRed,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: SaakhColors.darkBgStart,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.08),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: SaakhColors.accentTeal, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          backgroundColor: SaakhColors.accentTeal,
          foregroundColor: SaakhColors.darkBgStart,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  static ThemeData lightTheme() {
    const scheme = ColorScheme.light(
      primary: SaakhColors.accentTealDark,
      secondary: SaakhColors.receiveGreenDark,
      tertiary: SaakhColors.giveOrangeDark,
      surface: Colors.white,
      error: SaakhColors.dangerRed,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: SaakhColors.lightBgStart,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.85),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.teal.withValues(alpha: 0.25)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.teal.withValues(alpha: 0.25)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: SaakhColors.accentTealDark, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          backgroundColor: SaakhColors.accentTealDark,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
