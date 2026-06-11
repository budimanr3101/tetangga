import 'package:flutter/material.dart';

import 'package:tetangga_app/core/tenant/tenant_config.dart';

/// Design system color constants for the Tetangga app.
///
/// Dark mode palette matching the demo app aesthetic.
abstract final class AppColors {
  // Primary — Trust, community, growth
  static const Color primary = Color(0xFF14B8A6);
  static const Color primaryLight = Color(0xFF14B8A6);
  static const Color primaryDark = Color(0xFF0F766E);
  static const Color onPrimary = Color(0xFFFFFFFF);

  // Secondary — Attention, warmth
  static const Color secondary = Color(0xFFFBBF24);
  static const Color secondaryLight = Color(0xFFFBBF24);
  static const Color secondaryDark = Color(0xFFD97706);

  // Semantic
  static const Color error = Color(0xFFEF4444);
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color info = Color(0xFF3B82F6);

  // Surfaces (dark mode)
  static const Color background = Color(0xFF121212);
  static const Color surface = Color(0xFF1E1E1E);
  static const Color surfaceVariant = Color(0xFF2A2A2A);

  // Text (dark mode)
  static const Color textPrimary = Color(0xFFE8E8E8);
  static const Color textSecondary = Color(0xFF9E9E9E);
  static const Color textTertiary = Color(0xFF6B6B6B);
  static const Color textOnColor = Color(0xFFFFFFFF);

  // Borders & Dividers (dark mode)
  static const Color border = Color(0xFF333333);
  static const Color divider = Color(0xFF2A2A2A);
}

/// Generates [ThemeData] from tenant branding configuration.
///
/// If [branding] is null, uses the default design system colors.
/// Tenant branding can override primary and secondary colors.
class AppTheme {
  const AppTheme._();

  // Dark mode color constants
  static const _darkSurface = Color(0xFF1E1E1E);
  static const _darkCardBorder = Color(0xFF333333);
  static const _darkTextPrimary = Color(0xFFE8E8E8);
  static const _darkTextSecondary = Color(0xFF9E9E9E);
  static const _darkTextTertiary = Color(0xFF6B6B6B);
  static const _darkDivider = Color(0xFF2A2A2A);

  // Light mode color constants
  static const _lightBackground = Color(0xFFF8F9FA);
  static const _lightSurface = Color(0xFFFFFFFF);
  static const _lightTextPrimary = Color(0xFF1A1A1A);
  static const _lightTextSecondary = Color(0xFF666666);
  static const _lightTextTertiary = Color(0xFF999999);
  static const _lightBorder = Color(0xFFE0E0E0);
  static const _lightDivider = Color(0xFFEEEEEE);

  /// Build a light [ThemeData] from optional [TenantBranding].
  static ThemeData buildLight({TenantBranding? branding}) {
    final primaryColor = branding != null
        ? _parseColor(branding.primaryColor, AppColors.primaryLight)
        : AppColors.primaryLight;
    final secondaryColor = branding != null
        ? _parseColor(branding.secondaryColor, AppColors.secondary)
        : AppColors.secondary;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: _lightBackground,
      colorScheme: ColorScheme.light(
        primary: primaryColor,
        secondary: secondaryColor,
        surface: _lightSurface,
        error: AppColors.error,
        onPrimary: Colors.white,
        onSurface: _lightTextPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _lightSurface,
        foregroundColor: _lightTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: _lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _lightBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: _lightSurface,
        height: 64,
        indicatorColor: primaryColor.withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: primaryColor,
            );
          }
          return const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: _lightTextSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: primaryColor, size: 24);
          }
          return const IconThemeData(color: _lightTextSecondary, size: 24);
        }),
      ),
      dividerColor: _lightDivider,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _lightSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: primaryColor),
        ),
        labelStyle: const TextStyle(color: _lightTextSecondary, fontSize: 14),
        hintStyle: const TextStyle(color: _lightTextTertiary),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: primaryColor),
      ),
    );
  }

  /// Build a dark [ThemeData] from optional [TenantBranding].
  static ThemeData buildDark({TenantBranding? branding}) {
    final primaryColor = branding != null
        ? _parseColor(branding.primaryColor, AppColors.primaryLight)
        : AppColors.primaryLight;
    final secondaryColor = branding != null
        ? _parseColor(branding.secondaryColor, AppColors.secondary)
        : AppColors.secondary;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: ColorScheme.dark(
        primary: primaryColor,
        secondary: secondaryColor,
        surface: _darkSurface,
        error: AppColors.error,
        onPrimary: Colors.white,
        onSurface: _darkTextPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _darkSurface,
        foregroundColor: _darkTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: _darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _darkCardBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: _darkSurface,
        height: 64,
        indicatorColor: primaryColor.withValues(alpha: 0.15),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: primaryColor,
            );
          }
          return const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: _darkTextSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: primaryColor, size: 24);
          }
          return const IconThemeData(color: _darkTextSecondary, size: 24);
        }),
      ),
      dividerColor: _darkDivider,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _darkSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _darkCardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _darkCardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: primaryColor),
        ),
        labelStyle: const TextStyle(color: _darkTextSecondary, fontSize: 14),
        hintStyle: const TextStyle(color: _darkTextTertiary),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: primaryColor),
      ),
    );
  }

  /// Build a [ThemeData] from optional [TenantBranding] and [Brightness].
  static ThemeData build({TenantBranding? branding, Brightness brightness = Brightness.dark}) {
    return brightness == Brightness.light
        ? buildLight(branding: branding)
        : buildDark(branding: branding);
  }

  /// Parse a hex color string (e.g., '#0D9488') to a [Color].
  ///
  /// Returns [fallback] if parsing fails.
  static Color _parseColor(String hex, Color fallback) {
    try {
      final cleaned = hex.replaceFirst('#', '');
      if (cleaned.length == 6) {
        return Color(int.parse('FF$cleaned', radix: 16));
      }
      if (cleaned.length == 8) {
        return Color(int.parse(cleaned, radix: 16));
      }
      return fallback;
    } catch (_) {
      return fallback;
    }
  }
}
