import 'package:flutter/material.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Consistent user avatar widget used across the app.
///
/// Shows the user's photo if available, otherwise displays
/// a colored circle with the user's initial letter.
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

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.15),
        image: imageUrl != null && imageUrl!.isNotEmpty
            ? DecorationImage(
                image: NetworkImage(imageUrl!),
                fit: BoxFit.cover,
                onError: (_, __) {},
              )
            : null,
      ),
      child: imageUrl == null || imageUrl!.isEmpty
          ? Center(
              child: Text(
                initial,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            )
          : null,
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
