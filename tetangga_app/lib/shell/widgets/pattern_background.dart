import 'package:flutter/material.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Dark mode background with subtle doodle pattern overlay.
///
/// Renders the bg pattern image at low opacity with inverted colors
/// to create a subtle silhouette effect on dark background.
class PatternBackground extends StatelessWidget {
  final Widget child;
  final double opacity;

  const PatternBackground({
    super.key,
    required this.child,
    this.opacity = 0.06,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Dark background
        Positioned.fill(
          child: Container(color: AppColors.background),
        ),
        // Pattern overlay — invert colors so white bg becomes dark, blue icons become light
        Positioned.fill(
          child: Opacity(
            opacity: opacity,
            child: ColorFiltered(
              colorFilter: const ColorFilter.matrix(<double>[
                -1,  0,  0, 0, 255,
                 0, -1,  0, 0, 255,
                 0,  0, -1, 0, 255,
                 0,  0,  0, 1,   0,
              ]),
              child: Image.asset(
                'assets/images/bg_pattern.png',
                repeat: ImageRepeat.repeat,
                fit: BoxFit.none,
              ),
            ),
          ),
        ),
        // Actual content
        Positioned.fill(child: child),
      ],
    );
  }
}
