import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tetangga_app/core/tenant/tenant_config.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

void main() {
  group('AppTheme', () {
    group('build without branding', () {
      late ThemeData theme;

      setUp(() {
        theme = AppTheme.build();
      });

      test('uses Material 3', () {
        expect(theme.useMaterial3, isTrue);
      });

      test('uses default primary color (Teal 600)', () {
        expect(theme.colorScheme.primary, equals(AppColors.primary));
      });

      test('uses default secondary color (Amber 500)', () {
        expect(theme.colorScheme.secondary, equals(AppColors.secondary));
      });

      test('uses correct background color', () {
        expect(theme.scaffoldBackgroundColor, equals(AppColors.background));
      });

      test('uses correct surface color', () {
        expect(theme.colorScheme.surface, equals(AppColors.surface));
      });

      test('uses correct error color', () {
        expect(theme.colorScheme.error, equals(AppColors.error));
      });

      test('card theme has 12px border radius', () {
        final shape = theme.cardTheme.shape as RoundedRectangleBorder;
        final radius = shape.borderRadius as BorderRadius;
        expect(radius.topLeft.x, equals(12));
      });

      test('card theme has border', () {
        final shape = theme.cardTheme.shape as RoundedRectangleBorder;
        expect(shape.side.color, equals(AppColors.border));
      });

      test('navigation bar height is 64', () {
        expect(theme.navigationBarTheme.height, equals(64));
      });
    });

    group('build with tenant branding', () {
      test('overrides primary color from branding', () {
        const branding = TenantBranding(
          primaryColor: '#FF5733',
          secondaryColor: '#F59E0B',
        );

        final theme = AppTheme.build(branding: branding);

        expect(
          theme.colorScheme.primary,
          equals(const Color(0xFFFF5733)),
        );
      });

      test('overrides secondary color from branding', () {
        const branding = TenantBranding(
          primaryColor: '#0D9488',
          secondaryColor: '#8B5CF6',
        );

        final theme = AppTheme.build(branding: branding);

        expect(
          theme.colorScheme.secondary,
          equals(const Color(0xFF8B5CF6)),
        );
      });

      test('falls back to default on invalid hex', () {
        const branding = TenantBranding(
          primaryColor: 'not-a-color',
          secondaryColor: 'invalid',
        );

        final theme = AppTheme.build(branding: branding);

        expect(theme.colorScheme.primary, equals(AppColors.primary));
        expect(theme.colorScheme.secondary, equals(AppColors.secondary));
      });
    });

    group('typography', () {
      late ThemeData theme;

      setUp(() {
        theme = AppTheme.build();
      });

      test('headlineLarge is 24px bold', () {
        expect(theme.textTheme.headlineLarge?.fontSize, equals(24));
        expect(theme.textTheme.headlineLarge?.fontWeight, equals(FontWeight.w700));
      });

      test('headlineMedium is 20px semibold', () {
        expect(theme.textTheme.headlineMedium?.fontSize, equals(20));
        expect(theme.textTheme.headlineMedium?.fontWeight, equals(FontWeight.w600));
      });

      test('headlineSmall is 18px semibold', () {
        expect(theme.textTheme.headlineSmall?.fontSize, equals(18));
        expect(theme.textTheme.headlineSmall?.fontWeight, equals(FontWeight.w600));
      });

      test('bodyLarge is 16px regular', () {
        expect(theme.textTheme.bodyLarge?.fontSize, equals(16));
        expect(theme.textTheme.bodyLarge?.fontWeight, equals(FontWeight.w400));
      });

      test('bodyMedium is 14px regular', () {
        expect(theme.textTheme.bodyMedium?.fontSize, equals(14));
        expect(theme.textTheme.bodyMedium?.fontWeight, equals(FontWeight.w400));
      });

      test('bodySmall is 12px regular', () {
        expect(theme.textTheme.bodySmall?.fontSize, equals(12));
        expect(theme.textTheme.bodySmall?.fontWeight, equals(FontWeight.w400));
      });

      test('labelLarge is 14px medium', () {
        expect(theme.textTheme.labelLarge?.fontSize, equals(14));
        expect(theme.textTheme.labelLarge?.fontWeight, equals(FontWeight.w500));
      });

      test('labelMedium is 12px medium', () {
        expect(theme.textTheme.labelMedium?.fontSize, equals(12));
        expect(theme.textTheme.labelMedium?.fontWeight, equals(FontWeight.w500));
      });

      test('labelSmall is 11px medium', () {
        expect(theme.textTheme.labelSmall?.fontSize, equals(11));
        expect(theme.textTheme.labelSmall?.fontWeight, equals(FontWeight.w500));
      });
    });

    group('component styling', () {
      late ThemeData theme;

      setUp(() {
        theme = AppTheme.build();
      });

      test('chip theme has 16px pill radius', () {
        final shape = theme.chipTheme.shape as RoundedRectangleBorder;
        final radius = shape.borderRadius as BorderRadius;
        expect(radius.topLeft.x, equals(16));
      });

      test('input decoration has 8px radius', () {
        final border =
            theme.inputDecorationTheme.border as OutlineInputBorder;
        expect(border.borderRadius.topLeft.x, equals(8));
      });
    });
  });
}
