import 'package:flutter/material.dart';

/// Subtle ambient background for the main shell.
///
/// Renders an opaque base with two very soft radial glows in the brand teal —
/// top-left and bottom-right — to give the UI depth without hurting text contrast.
///
/// Adapts automatically to light or dark mode via [Theme.of(context).brightness].
///
/// IMPORTANT: This is fully OPAQUE (the base color fills the whole area), so
/// it is safe to place behind transparent tab scaffolds — it will not cause
/// page "ghosting" during navigation the way a transparent root would.
class AmbientBackground extends StatelessWidget {
  final Widget child;

  const AmbientBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final secondary = theme.colorScheme.secondary;
    final isDark = theme.brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(color: theme.scaffoldBackgroundColor),
      child: Stack(
        children: [
          // Top-left soft glow
          Positioned(
            top: -120,
            left: -100,
            child: _Glow(
              color: primary,
              size: 360,
              opacity: isDark ? 0.10 : 0.06,
            ),
          ),
          // Bottom-right soft glow (secondary accent)
          Positioned(
            bottom: -140,
            right: -120,
            child: _Glow(
              color: secondary,
              size: 320,
              opacity: isDark ? 0.06 : 0.03,
            ),
          ),
          // Actual content
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

/// A single soft radial glow blob.
class _Glow extends StatelessWidget {
  final Color color;
  final double size;
  final double opacity;

  const _Glow({
    required this.color,
    required this.size,
    required this.opacity,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}
