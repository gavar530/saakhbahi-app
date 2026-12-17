import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Full-screen blue-green gradient backdrop supporting Dark and Light modes.
class GradientScaffoldBackground extends StatelessWidget {
  final Widget child;

  const GradientScaffoldBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [
                  SaakhColors.darkBgStart,
                  SaakhColors.darkBgMid,
                  SaakhColors.darkBgEnd,
                ]
              : const [
                  SaakhColors.lightBgStart,
                  SaakhColors.lightBgMid,
                  SaakhColors.lightBgEnd,
                ],
        ),
      ),
      child: child,
    );
  }
}

/// Performance-aware Glassmorphism container.
/// When [lowRamMode] is true, skips BackdropFilter blur to keep 60fps on low-RAM phones.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final bool lowRamMode;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = 20,
    this.lowRamMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark
        ? Colors.white.withValues(alpha: lowRamMode ? 0.11 : 0.08)
        : Colors.white.withValues(alpha: lowRamMode ? 0.90 : 0.72);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.teal.withValues(alpha: 0.18);

    final decorated = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
            blurRadius: lowRamMode ? 8 : 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );

    if (lowRamMode) {
      return decorated;
    }

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: decorated,
        ),
      ),
    );
  }
}
