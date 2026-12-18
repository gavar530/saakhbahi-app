import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

// =============================================================================
// GlassConfig
// =============================================================================

/// Optional app-wide switch for low-RAM phones.
///
/// Wrap your app (or a subtree) once and every [GlassCard] that does not set
/// `lowRamMode` itself will follow it:
///
/// ```dart
/// GlassConfig(lowRamMode: prefs.lowRamMode, child: ...)
/// ```
class GlassConfig extends InheritedWidget {
  const GlassConfig({
    super.key,
    required this.lowRamMode,
    required super.child,
  });

  final bool lowRamMode;

  static bool lowRamOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<GlassConfig>()
            ?.lowRamMode ??
        false;
  }

  @override
  bool updateShouldNotify(GlassConfig oldWidget) =>
      oldWidget.lowRamMode != lowRamMode;
}

// =============================================================================
// GradientScaffoldBackground
// =============================================================================

/// Full-screen blue-green gradient backdrop (Dark + Light) with two soft,
/// static glow orbs that give the glass panels something to refract.
///
/// The glow layer is isolated in a [RepaintBoundary] and never animates, so it
/// costs almost nothing on low-end phones.
class GradientScaffoldBackground extends StatelessWidget {
  const GradientScaffoldBackground({
    super.key,
    required this.child,
    this.showGlow = true,
    this.safeArea = false,
  });

  final Widget child;

  /// Soft teal / sky glow in two corners. Set false for a plain gradient.
  final bool showGlow;

  /// Wraps [child] in a [SafeArea] (the gradient still paints edge to edge).
  final bool safeArea;

  @override
  Widget build(BuildContext context) {
    final SaakhTheme tokens = context.saakh;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Widget content = safeArea ? SafeArea(child: child) : child;

    return DecoratedBox(
      decoration: BoxDecoration(gradient: tokens.backgroundGradient),
      child: showGlow
          ? Stack(
              // Passes the parent's constraints to [content] unchanged, so
              // layouts behave exactly like a plain Container.
              fit: StackFit.passthrough,
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: IgnorePointer(child: _GlowOrbs(isDark: isDark)),
                  ),
                ),
                content,
              ],
            )
          : content,
    );
  }
}

class _GlowOrbs extends StatelessWidget {
  const _GlowOrbs({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final double diameter = MediaQuery.sizeOf(context).shortestSide * 1.15;

    return Stack(
      children: [
        Positioned(
          top: -diameter * 0.35,
          left: -diameter * 0.30,
          width: diameter,
          height: diameter,
          child: _Orb(
            color: SaakhColors.accentTeal.withValues(alpha: isDark ? 0.18 : 0.24),
          ),
        ),
        Positioned(
          bottom: -diameter * 0.40,
          right: -diameter * 0.35,
          width: diameter,
          height: diameter,
          child: _Orb(
            color: SaakhColors.accentSky.withValues(alpha: isDark ? 0.14 : 0.28),
          ),
        ),
      ],
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

// =============================================================================
// GlassCard
// =============================================================================

/// Premium, performance-aware glassmorphism panel.
///
/// * Frosted blur ([BackdropFilter]) with a light "sheen" gradient.
/// * Gradient edge border (bright top-left, soft bottom-right).
/// * Soft shadow drawn only OUTSIDE the card, so the glass stays crystal clear.
/// * Optional tap handling with ripple, semantics and accent [tint].
/// * Falls back to a cheap solid-ish panel (no blur) when [lowRamMode] is on
///   or when the user enabled the system "high contrast" setting.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.borderRadius,
    this.lowRamMode,
    this.strong = false,
    this.tint,
    this.blurSigma,
    this.borderWidth = 1.2,
    this.showShadow = true,
    this.width,
    this.height,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  /// Corner radius. Defaults to the theme's glass radius (24).
  final double? borderRadius;

  /// `true` = no blur (fast). `false` = blur. `null` = follow [GlassConfig].
  final bool? lowRamMode;

  /// A slightly more opaque glass, good for important cards (balance, totals).
  final bool strong;

  /// Optional accent that softly colors the glass and its edge,
  /// e.g. `context.saakh.receive` or `context.saakh.give`.
  final Color? tint;

  /// Overrides the blur strength.
  final double? blurSigma;

  final double borderWidth;
  final bool showShadow;
  final double? width;
  final double? height;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Screen-reader label for the whole card.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final SaakhTheme tokens = context.saakh;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final bool highContrast = MediaQuery.highContrastOf(context);
    final bool low = lowRamMode ?? GlassConfig.lowRamOf(context);
    final bool useBlur = !low && !highContrast;

    final double radius = borderRadius ?? tokens.glassRadius;
    final BorderRadius clipRadius = BorderRadius.circular(radius);
    final Color? tintColor = tint;

    // ---- Fill ---------------------------------------------------------------
    Color baseFill;
    if (highContrast) {
      baseFill = scheme.surfaceContainerHigh;
    } else if (low) {
      baseFill = isDark
          ? scheme.surfaceContainerHigh.withValues(alpha: 0.88)
          : Colors.white.withValues(alpha: 0.92);
    } else {
      baseFill = strong ? tokens.glassFillStrong : tokens.glassFill;
    }

    Color fillStart;
    if (highContrast) {
      fillStart = baseFill;
    } else if (useBlur) {
      fillStart = tokens.glassSheen;
    } else {
      fillStart = Color.alphaBlend(tokens.glassSheen, baseFill);
    }

    if (tintColor != null) {
      final Color overlay = tintColor.withValues(alpha: isDark ? 0.16 : 0.12);
      baseFill = Color.alphaBlend(overlay, baseFill);
      fillStart = Color.alphaBlend(overlay, fillStart);
    }

    // ---- Border -------------------------------------------------------------
    Color borderStart = highContrast
        ? scheme.outline
        : (isDark ? const Color(0x61FFFFFF) : const Color(0xF2FFFFFF));
    Color borderEnd = highContrast
        ? scheme.outline
        : (isDark ? const Color(0x0FFFFFFF) : tokens.glassBorder);
    if (tintColor != null && !highContrast) {
      borderStart = Color.alphaBlend(tintColor.withValues(alpha: 0.35), borderStart);
      borderEnd = Color.alphaBlend(tintColor.withValues(alpha: 0.45), borderEnd);
    }
    final double effectiveBorderWidth = highContrast ? 2.0 : borderWidth;

    // ---- Content (with optional ripple) -------------------------------------
    Widget content = Padding(padding: padding, child: child);
    if (onTap != null || onLongPress != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: clipRadius,
          splashColor: scheme.primary.withValues(alpha: 0.10),
          highlightColor: scheme.primary.withValues(alpha: 0.06),
          child: content,
        ),
      );
    }

    // ---- Glass panel --------------------------------------------------------
    Widget panel = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [fillStart, baseFill],
        ),
      ),
      child: content,
    );

    if (useBlur) {
      // Tuned for smooth 60fps; GlassCard.blurSigma can override.
      final double sigma = blurSigma ?? tokens.glassBlur * 0.6;
      panel = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: panel,
      );
    }

    // ---- Assemble: shadow (outside only) -> clip -> border on top -----------
    Widget card = CustomPaint(
      painter: showShadow
          ? _GlassShadowPainter(
              radius: radius,
              color: tokens.glassShadow,
              blur: low ? 8 : 24,
              offset: Offset(0, low ? 4 : 10),
            )
          : null,
      child: ClipRRect(
        borderRadius: clipRadius,
        child: CustomPaint(
          foregroundPainter: _GlassBorderPainter(
            radius: radius,
            width: effectiveBorderWidth,
            startColor: borderStart,
            endColor: borderEnd,
          ),
          child: panel,
        ),
      ),
    );

    card = RepaintBoundary(child: card);

    if (width != null || height != null) {
      card = SizedBox(width: width, height: height, child: card);
    }
    if (margin != null) {
      card = Padding(padding: margin!, child: card);
    }
    if (semanticLabel != null) {
      card = Semantics(
        container: true,
        label: semanticLabel,
        button: onTap != null,
        child: card,
      );
    }
    return card;
  }
}

// =============================================================================
// Painters
// =============================================================================

/// Paints a blurred shadow only OUTSIDE the card shape. A normal BoxShadow
/// also darkens the inside of a translucent card, which makes glass look dirty;
/// it is also invisible when placed inside a ClipRRect.
class _GlassShadowPainter extends CustomPainter {
  const _GlassShadowPainter({
    required this.radius,
    required this.color,
    required this.blur,
    required this.offset,
  });

  final double radius;
  final Color color;
  final double blur;
  final Offset offset;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    final RRect card = RRect.fromRectAndRadius(bounds, Radius.circular(radius));
    final double spread = blur * 3 + offset.distance;

    final Path outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(bounds.inflate(spread))
      ..addRRect(card);

    canvas.save();
    canvas.clipPath(outside);
    canvas.drawRRect(
      card.shift(offset),
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur / 2),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GlassShadowPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.color != color ||
        oldDelegate.blur != blur ||
        oldDelegate.offset != offset;
  }
}

/// Gradient hairline border: bright on the top-left (light hits the glass),
/// fading toward the bottom-right.
class _GlassBorderPainter extends CustomPainter {
  const _GlassBorderPainter({
    required this.radius,
    required this.width,
    required this.startColor,
    required this.endColor,
  });

  final double radius;
  final double width;
  final Color startColor;
  final Color endColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    final double innerRadius = radius - width / 2;
    final RRect rrect = RRect.fromRectAndRadius(
      bounds.deflate(width / 2),
      Radius.circular(innerRadius < 0 ? 0 : innerRadius),
    );

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..isAntiAlias = true
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [startColor, endColor],
      ).createShader(bounds);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _GlassBorderPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.width != width ||
        oldDelegate.startColor != startColor ||
        oldDelegate.endColor != endColor;
  }
}
