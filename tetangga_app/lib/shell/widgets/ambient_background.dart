import 'package:flutter/material.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Subtle ambient background for the main shell.
///
/// Renders an opaque dark base (`AppColors.background`) with two very soft
/// radial glows in the brand teal — top-left and bottom-right — to give the
/// dark UI depth without hurting text contrast.
///
/// Design rationale (ui-ux-pro-max skill):
/// - Base: OLED Dark Mode (#121212) — performance + WCAG AAA
/// - Overlay: Aurora/Gradient-Mesh ambient glow, kept very low alpha so the
///   anti-pattern "text contrast" is avoided.
///
/// IMPORTANT: This is fully OPAQUE (the base color fills the whole area), so
/// it is safe to place behind transparent tab scaffolds — it will not cause
/// page "ghosting" during navigation the way a transparent root would.
class AmbientBackground extends StatelessWidget {
  final Widget child;

  const AmbientBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return DecoratedBox(
      decoration: const BoxDecoration(color: AppColors.background),
      child: Stack(
        children: [
          // Top-left soft glow
          Positioned(
            top: -120,
            left: -100,
            child: _Glow(color: primary, size: 360, opacity: 0.10),
          ),
          // Bottom-right soft glow (secondary accent)
          Positioned(
            bottom: -140,
            right: -120,
            child: _Glow(color: AppColors.secondary, size: 320, opacity: 0.06),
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
