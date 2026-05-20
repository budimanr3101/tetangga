import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Consistent user avatar widget used across the app.
///
/// Shows the user's photo if available with a shimmer skeleton while loading,
/// otherwise displays a colored circle with the user's initial letter.
/// Color is deterministic based on the user's name.
class UserAvatar extends StatelessWidget {
  final String? imageUrl;
  final String name;
  final double size;
  final double fontSize;

  const UserAvatar({
    super.key,
    this.imageUrl,
    required this.name,
    this.size = 40,
    this.fontSize = 16,
  });

  @override
  Widget build(BuildContext context) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    final color = _colorForName(name);

    // No image — show initial
    if (imageUrl == null || imageUrl!.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.15),
        ),
        child: Center(
          child: Text(
            initial,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      );
    }

    // Has image — use CachedNetworkImage with skeleton loading
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: CachedNetworkImage(
          imageUrl: imageUrl!,
          fit: BoxFit.cover,
          placeholder: (_, _) => _SkeletonCircle(size: size),
          errorWidget: (_, _, _) => Container(
            color: color.withValues(alpha: 0.15),
            child: Center(
              child: Text(
                initial,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Generate a consistent color based on the user's name.
  /// Same name always gets the same color.
  static Color _colorForName(String name) {
    if (name.isEmpty) return AppColors.primary;

    final colors = [
      AppColors.primary,        // Teal
      const Color(0xFF6366F1),  // Indigo
      const Color(0xFFEC4899),  // Pink
      const Color(0xFFF97316),  // Orange
      const Color(0xFF8B5CF6),  // Violet
      const Color(0xFF06B6D4),  // Cyan
      const Color(0xFF84CC16),  // Lime
      const Color(0xFFEF4444),  // Red
    ];

    int hash = 0;
    for (int i = 0; i < name.length; i++) {
      hash = name.codeUnitAt(i) + ((hash << 5) - hash);
    }

    return colors[hash.abs() % colors.length];
  }
}

/// Animated skeleton circle placeholder while image loads.
class _SkeletonCircle extends StatefulWidget {
  final double size;
  const _SkeletonCircle({required this.size});

  @override
  State<_SkeletonCircle> createState() => _SkeletonCircleState();
}

class _SkeletonCircleState extends State<_SkeletonCircle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    _animation = Tween<double>(begin: 0.3, end: 0.7).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (_, _) => Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.border.withValues(alpha: _animation.value),
        ),
      ),
    );
  }
}
