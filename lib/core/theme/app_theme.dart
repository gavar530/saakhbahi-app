import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

/// Semantic color tokens for SaakhBahi.
///
/// Palette idea: deep ocean blue-teal + soft aqua. Blue/teal is the most
/// widely liked colour family across genders, countries and cultures, and it
/// is calm on the eyes for long sessions. We deliberately avoid colours tied to
/// any religion, party or brand as the main identity colour.
///
/// Always pair colors with icons and labels for color-blind accessibility.
class SaakhColors {
  // Deep midnight blue-teal gradient (Dark Mode)
  static const Color darkBgStart = Color(0xFF081624);
  static const Color darkBgMid = Color(0xFF0B2A3A);
  static const Color darkBgEnd = Color(0xFF0E4140);

  // Soft misty teal-white gradient (Light Mode) - low glare, no pure white
  static const Color lightBgStart = Color(0xFFE9F5F6);
  static const Color lightBgMid = Color(0xFFF5FAFB);
  static const Color lightBgEnd = Color(0xFFDDEFEF);

  // Semantic accounting colors (softer, easier on the eyes)
  static const Color receiveGreen = Color(0xFF34D399);
  static const Color receiveGreenDark = Color(0xFF15803D);
  static const Color giveOrange = Color(0xFFFB923C);
  static const Color giveOrangeDark = Color(0xFFC2410C);

  // Brand accents
  static const Color accentTeal = Color(0xFF2DD4BF);
  static const Color accentTealDark = Color(0xFF0F766E);
  static const Color accentSky = Color(0xFF7DD3FC);
  static const Color accentSkyDark = Color(0xFF0369A1);
  static const Color accentGold = Color(0xFFF5C26B);
  static const Color accentGoldDark = Color(0xFF9A6B0A);

  // Danger
  static const Color dangerRed = Color(0xFFEF4444);
  static const Color dangerRedDark = Color(0xFFC62828);
}

/// Text helpers.
class SaakhText {
  /// Fixed-width digits so amounts line up in columns (ledger style).
  static TextStyle amount([TextStyle? base]) {
    return (base ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
      fontWeight: FontWeight.w700,
    );
  }
}

/// Design tokens that ThemeData cannot hold by itself (glass panel look,
/// background gradient, semantic money colors).
///
/// Usage in any widget:
/// ```dart
/// final t = context.saakh;
/// Container(decoration: t.glassDecoration());
/// ```
@immutable
class SaakhTheme extends ThemeExtension<SaakhTheme> {
  const SaakhTheme({
    required this.bgStart,
    required this.bgMid,
    required this.bgEnd,
    required this.glassSheen,
    required this.glassFill,
    required this.glassFillStrong,
    required this.glassBorder,
    required this.glassShadow,
    required this.glassBlur,
    required this.glassRadius,
    required this.receive,
    required this.receiveSoft,
    required this.give,
    required this.giveSoft,
    required this.danger,
  });

  final Color bgStart;
  final Color bgMid;
  final Color bgEnd;

  /// Brighter top-left edge of a glass panel (light reflection).
  final Color glassSheen;
  final Color glassFill;
  final Color glassFillStrong;
  final Color glassBorder;
  final Color glassShadow;

  /// Sigma value to use with `ImageFilter.blur` inside a `BackdropFilter`.
  final double glassBlur;
  final double glassRadius;

  final Color receive;
  final Color receiveSoft;
  final Color give;
  final Color giveSoft;
  final Color danger;

  static const SaakhTheme dark = SaakhTheme(
    bgStart: SaakhColors.darkBgStart,
    bgMid: SaakhColors.darkBgMid,
    bgEnd: SaakhColors.darkBgEnd,
    glassSheen: Color(0x26FFFFFF),
    glassFill: Color(0x12FFFFFF),
    glassFillStrong: Color(0x1FFFFFFF),
    glassBorder: Color(0x24FFFFFF),
    glassShadow: Color(0x47000000),
    glassBlur: 24,
    glassRadius: 24,
    receive: SaakhColors.receiveGreen,
    receiveSoft: Color(0x2634D399),
    give: SaakhColors.giveOrange,
    giveSoft: Color(0x26FB923C),
    danger: SaakhColors.dangerRed,
  );

  static const SaakhTheme light = SaakhTheme(
    bgStart: SaakhColors.lightBgStart,
    bgMid: SaakhColors.lightBgMid,
    bgEnd: SaakhColors.lightBgEnd,
    glassSheen: Color(0xE6FFFFFF),
    glassFill: Color(0xA3FFFFFF),
    glassFillStrong: Color(0xD1FFFFFF),
    glassBorder: Color(0x240F766E),
    glassShadow: Color(0x1A0B3B3A),
    glassBlur: 22,
    glassRadius: 24,
    receive: SaakhColors.receiveGreenDark,
    receiveSoft: Color(0x1A15803D),
    give: SaakhColors.giveOrangeDark,
    giveSoft: Color(0x1AC2410C),
    danger: SaakhColors.dangerRedDark,
  );

  /// Full-screen background gradient for the current brightness.
  LinearGradient get backgroundGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [bgStart, bgMid, bgEnd],
        stops: const [0.0, 0.55, 1.0],
      );

  /// Ready-made glass panel decoration (translucent fill + light edge + soft shadow).
  /// Wrap the child in a `BackdropFilter` with [glassBlur] for the real frosted effect.
  BoxDecoration glassDecoration({
    double? radius,
    bool strong = false,
    bool shadow = true,
  }) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius ?? glassRadius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [glassSheen, strong ? glassFillStrong : glassFill],
      ),
      border: Border.all(color: glassBorder),
      boxShadow: shadow
          ? [
              BoxShadow(
                color: glassShadow,
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ]
          : null,
    );
  }

  @override
  SaakhTheme copyWith({
    Color? bgStart,
    Color? bgMid,
    Color? bgEnd,
    Color? glassSheen,
    Color? glassFill,
    Color? glassFillStrong,
    Color? glassBorder,
    Color? glassShadow,
    double? glassBlur,
    double? glassRadius,
    Color? receive,
    Color? receiveSoft,
    Color? give,
    Color? giveSoft,
    Color? danger,
  }) {
    return SaakhTheme(
      bgStart: bgStart ?? this.bgStart,
      bgMid: bgMid ?? this.bgMid,
      bgEnd: bgEnd ?? this.bgEnd,
      glassSheen: glassSheen ?? this.glassSheen,
      glassFill: glassFill ?? this.glassFill,
      glassFillStrong: glassFillStrong ?? this.glassFillStrong,
      glassBorder: glassBorder ?? this.glassBorder,
      glassShadow: glassShadow ?? this.glassShadow,
      glassBlur: glassBlur ?? this.glassBlur,
      glassRadius: glassRadius ?? this.glassRadius,
      receive: receive ?? this.receive,
      receiveSoft: receiveSoft ?? this.receiveSoft,
      give: give ?? this.give,
      giveSoft: giveSoft ?? this.giveSoft,
      danger: danger ?? this.danger,
    );
  }

  @override
  SaakhTheme lerp(ThemeExtension<SaakhTheme>? other, double t) {
    if (other is! SaakhTheme) return this;
    return SaakhTheme(
      bgStart: Color.lerp(bgStart, other.bgStart, t)!,
      bgMid: Color.lerp(bgMid, other.bgMid, t)!,
      bgEnd: Color.lerp(bgEnd, other.bgEnd, t)!,
      glassSheen: Color.lerp(glassSheen, other.glassSheen, t)!,
      glassFill: Color.lerp(glassFill, other.glassFill, t)!,
      glassFillStrong: Color.lerp(glassFillStrong, other.glassFillStrong, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      glassShadow: Color.lerp(glassShadow, other.glassShadow, t)!,
      glassBlur: glassBlur + (other.glassBlur - glassBlur) * t,
      glassRadius: glassRadius + (other.glassRadius - glassRadius) * t,
      receive: Color.lerp(receive, other.receive, t)!,
      receiveSoft: Color.lerp(receiveSoft, other.receiveSoft, t)!,
      give: Color.lerp(give, other.give, t)!,
      giveSoft: Color.lerp(giveSoft, other.giveSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

extension SaakhThemeContext on BuildContext {
  /// Safe access to SaakhTheme tokens (never null).
  SaakhTheme get saakh {
    final theme = Theme.of(this);
    return theme.extension<SaakhTheme>() ??
        (theme.brightness == Brightness.dark
            ? SaakhTheme.dark
            : SaakhTheme.light);
  }
}

class AppTheme {
  static ThemeData darkTheme() => _build(_darkScheme, SaakhTheme.dark);

  static ThemeData lightTheme() => _build(_lightScheme, SaakhTheme.light);

  // ---------------------------------------------------------------------------
  // Full Material 3 color schemes (every role defined, so no default purple
  // baseline colors leak into any widget).
  // ---------------------------------------------------------------------------

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: SaakhColors.accentTeal,
    onPrimary: Color(0xFF032B29),
    primaryContainer: Color(0xFF0F4C4A),
    onPrimaryContainer: Color(0xFFB9F5EE),
    secondary: SaakhColors.receiveGreen,
    onSecondary: Color(0xFF052E1F),
    secondaryContainer: Color(0xFF16394A),
    onSecondaryContainer: Color(0xFFCFE8F0),
    tertiary: SaakhColors.giveOrange,
    onTertiary: Color(0xFF3A1A04),
    tertiaryContainer: Color(0xFF5A2C0C),
    onTertiaryContainer: Color(0xFFFFDCC2),
    error: SaakhColors.dangerRed,
    onError: Color(0xFF3B0A0A),
    errorContainer: Color(0xFF5C1A1A),
    onErrorContainer: Color(0xFFFFD9D6),
    surface: Color(0xFF0F2537),
    onSurface: Color(0xFFE6F1F4),
    surfaceDim: Color(0xFF081A28),
    surfaceBright: Color(0xFF1F4258),
    surfaceContainerLowest: Color(0xFF0A1B2A),
    surfaceContainerLow: Color(0xFF0D2233),
    surfaceContainer: Color(0xFF112A3D),
    surfaceContainerHigh: Color(0xFF163246),
    surfaceContainerHighest: Color(0xFF1B3B50),
    onSurfaceVariant: Color(0xFFA9BFC9),
    outline: Color(0xFF6F8896),
    outlineVariant: Color(0xFF2A4558),
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: Color(0xFFE6F1F4),
    onInverseSurface: Color(0xFF0B1A26),
    inversePrimary: SaakhColors.accentTealDark,
    surfaceTint: Colors.transparent,
  );

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: SaakhColors.accentTealDark,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFCCF1EC),
    onPrimaryContainer: Color(0xFF03403C),
    secondary: SaakhColors.receiveGreenDark,
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFD6EAF0),
    onSecondaryContainer: Color(0xFF0E3340),
    tertiary: SaakhColors.giveOrangeDark,
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFFFE1D1),
    onTertiaryContainer: Color(0xFF4A1A04),
    error: SaakhColors.dangerRedDark,
    onError: Colors.white,
    errorContainer: Color(0xFFFFE0DD),
    onErrorContainer: Color(0xFF4A0B0B),
    surface: Colors.white,
    onSurface: Color(0xFF0F2229),
    surfaceDim: Color(0xFFD9E6EA),
    surfaceBright: Colors.white,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Color(0xFFF6FAFB),
    surfaceContainer: Color(0xFFEFF6F7),
    surfaceContainerHigh: Color(0xFFE8F1F3),
    surfaceContainerHighest: Color(0xFFE0ECEF),
    onSurfaceVariant: Color(0xFF4A6069),
    outline: Color(0xFF7A9099),
    outlineVariant: Color(0xFFC5D6DB),
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: Color(0xFF12303B),
    onInverseSurface: Color(0xFFEAF5F7),
    inversePrimary: Color(0xFF4FD1C5),
    surfaceTint: Colors.transparent,
  );

  // Hindi (Devanagari) needs generous line height so matras are never clipped,
  // and NO letter-spacing, otherwise the headline bar (shirorekha) breaks.
  static const TextTheme _textTheme = TextTheme(
    displayLarge: TextStyle(fontWeight: FontWeight.w800, height: 1.2),
    displayMedium: TextStyle(fontWeight: FontWeight.w800, height: 1.25),
    displaySmall: TextStyle(fontWeight: FontWeight.w700, height: 1.25),
    headlineLarge: TextStyle(fontWeight: FontWeight.w700, height: 1.3),
    headlineMedium: TextStyle(fontWeight: FontWeight.w700, height: 1.3),
    headlineSmall: TextStyle(fontWeight: FontWeight.w700, height: 1.35),
    titleLarge: TextStyle(fontWeight: FontWeight.w700, height: 1.35),
    titleMedium: TextStyle(fontWeight: FontWeight.w600, height: 1.4),
    titleSmall: TextStyle(fontWeight: FontWeight.w600, height: 1.4),
    bodyLarge: TextStyle(fontWeight: FontWeight.w400, height: 1.5),
    bodyMedium: TextStyle(fontWeight: FontWeight.w400, height: 1.5),
    bodySmall: TextStyle(fontWeight: FontWeight.w400, height: 1.45),
    labelLarge: TextStyle(fontWeight: FontWeight.w700, height: 1.35),
    labelMedium: TextStyle(fontWeight: FontWeight.w600, height: 1.35),
    labelSmall: TextStyle(fontWeight: FontWeight.w600, height: 1.35),
  );

  static ThemeData _build(ColorScheme scheme, SaakhTheme tokens) {
    final bool isDark = scheme.brightness == Brightness.dark;
    final Color scaffoldBg =
        isDark ? SaakhColors.darkBgStart : SaakhColors.lightBgStart;

    final RoundedRectangleBorder buttonShape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    const TextStyle buttonText =
        TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.3);

    final Color fieldBorderColor =
        isDark ? const Color(0x2EFFFFFF) : const Color(0x330F766E);

    OutlineInputBorder border(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    // Label / icon colors that correctly react to focus and error state.
    final WidgetStateTextStyle labelStyle =
        WidgetStateTextStyle.resolveWith((states) {
      if (states.contains(WidgetState.error)) {
        return TextStyle(color: scheme.error);
      }
      if (states.contains(WidgetState.focused)) {
        return TextStyle(color: scheme.primary, fontWeight: FontWeight.w600);
      }
      return TextStyle(color: scheme.onSurfaceVariant);
    });

    final WidgetStateColor fieldIconColor =
        WidgetStateColor.resolveWith((states) {
      if (states.contains(WidgetState.error)) return scheme.error;
      if (states.contains(WidgetState.focused)) return scheme.primary;
      return scheme.onSurfaceVariant;
    });

    final SystemUiOverlayStyle overlayStyle =
        (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      visualDensity: VisualDensity.standard,
      textTheme: _textTheme,
      extensions: <ThemeExtension<dynamic>>[tokens],

      // ---- App bar (transparent glass-ready, no tint when scrolling) --------
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: scheme.onSurface,
        iconTheme: IconThemeData(color: scheme.onSurface),
        actionsIconTheme: IconThemeData(color: scheme.onSurface),
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          height: 1.35,
          color: scheme.onSurface,
        ),
        systemOverlayStyle: overlayStyle,
      ),

      // ---- Glass cards -------------------------------------------------------
      cardTheme: CardThemeData(
        color: isDark ? tokens.glassFill : tokens.glassFillStrong,
        shadowColor: tokens.glassShadow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: tokens.glassBorder),
        ),
      ),

      // ---- Text fields -------------------------------------------------------
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? tokens.glassFill : tokens.glassFillStrong,
        isDense: false,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        labelStyle: labelStyle,
        floatingLabelStyle: labelStyle,
        hintStyle: TextStyle(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
        ),
        helperStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
        errorStyle: TextStyle(color: scheme.error, fontSize: 12, height: 1.3),
        errorMaxLines: 2,
        prefixIconColor: fieldIconColor,
        suffixIconColor: fieldIconColor,
        border: border(fieldBorderColor),
        enabledBorder: border(fieldBorderColor),
        disabledBorder: border(fieldBorderColor.withValues(alpha: 0.10)),
        focusedBorder: border(scheme.primary, 1.8),
        errorBorder: border(scheme.error),
        focusedErrorBorder: border(scheme.error, 1.8),
      ),

      // ---- Buttons -----------------------------------------------------------
      // NOTE: ElevatedButton is the full-width primary CTA (same as before).
      // Inside a Row wrap it in Expanded, or use FilledButton / OutlinedButton
      // which have a normal (finite) width.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: buttonShape,
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: scheme.onSurface.withValues(alpha: 0.12),
          disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
          elevation: 0,
          shadowColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 54),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 54),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: buttonShape,
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.6)),
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          foregroundColor: scheme.primary,
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 3,
        highlightElevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        extendedTextStyle: buttonText,
      ),

      // ---- Navigation --------------------------------------------------------
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        elevation: 0,
        backgroundColor: scheme.surface.withValues(alpha: isDark ? 0.72 : 0.80),
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: isDark ? 0.22 : 0.14),
        indicatorShape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final bool selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final bool selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            height: 1.3,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        backgroundColor: scheme.surface.withValues(alpha: isDark ? 0.72 : 0.80),
        selectedItemColor: scheme.primary,
        unselectedItemColor: scheme.onSurfaceVariant,
        showUnselectedLabels: true,
        selectedLabelStyle:
            const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        unselectedLabelStyle:
            const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, height: 1.3),
        unselectedLabelStyle:
            const TextStyle(fontWeight: FontWeight.w500, height: 1.3),
        overlayColor:
            WidgetStateProperty.all(scheme.primary.withValues(alpha: 0.08)),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(28)),
        ),
      ),

      // ---- Surfaces: dialogs, sheets, menus ---------------------------------
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: tokens.glassBorder),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        modalBackgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.4),
        dragHandleSize: const Size(40, 4),
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: tokens.glassBorder),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isDark ? scheme.surfaceContainerHighest : scheme.inverseSurface,
        actionTextColor: isDark ? scheme.primary : scheme.inversePrimary,
        contentTextStyle: TextStyle(
          fontSize: 14,
          height: 1.4,
          color: isDark ? scheme.onSurface : scheme.onInverseSurface,
        ),
        elevation: 0,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: isDark
              ? BorderSide(color: tokens.glassBorder)
              : BorderSide.none,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: TextStyle(fontSize: 12, color: scheme.onInverseSurface),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),

      // ---- Selection controls ------------------------------------------------
      chipTheme: ChipThemeData(
        backgroundColor: tokens.glassFill,
        selectedColor: scheme.primary.withValues(alpha: isDark ? 0.24 : 0.16),
        checkmarkColor: scheme.primary,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: tokens.glassFill,
          foregroundColor: scheme.onSurfaceVariant,
          selectedBackgroundColor:
              scheme.primary.withValues(alpha: isDark ? 0.24 : 0.16),
          selectedForegroundColor: scheme.primary,
          side: BorderSide(color: scheme.outlineVariant),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: 0.38);
          }
          return states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: 0.12);
          }
          return states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? Colors.transparent
              : scheme.outline;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        checkColor: WidgetStateProperty.all(scheme.onPrimary),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: 0.12);
          }
          return states.contains(WidgetState.selected)
              ? scheme.primary
              : Colors.transparent;
        }),
        side: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return BorderSide.none;
          return BorderSide(color: scheme.outline, width: 1.6);
        }),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: 0.38);
          }
          return states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.outline;
        }),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 6,
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.primary.withValues(alpha: 0.2),
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.14),
        valueIndicatorColor: scheme.inverseSurface,
        valueIndicatorTextStyle: TextStyle(color: scheme.onInverseSurface),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.primary.withValues(alpha: 0.15),
        linearMinHeight: 6,
        refreshBackgroundColor: scheme.surfaceContainerHigh,
      ),

      // ---- Lists, dividers, scrollbars, text selection ----------------------
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minVerticalPadding: 8,
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: isDark ? 0.6 : 0.8),
        thickness: 1,
        space: 1,
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(8),
        thickness: WidgetStateProperty.all(4),
        thumbColor:
            WidgetStateProperty.all(scheme.primary.withValues(alpha: 0.45)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.30),
        selectionHandleColor: scheme.primary,
      ),
    );
  }
}
