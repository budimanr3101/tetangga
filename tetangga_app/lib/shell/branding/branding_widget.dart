import 'package:flutter/material.dart';

import 'package:tetangga_app/core/tenant/tenant_config.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Displays tenant logo and community name.
///
/// Used in the app bar or home screen header. Shows the community
/// name in headlineMedium style and the logo from URL if available,
/// falling back to a community icon.
class BrandingWidget extends StatelessWidget {
  /// The tenant configuration to display branding for.
  final TenantConfig tenantConfig;

  /// Whether to show the logo alongside the name.
  final bool showLogo;

  const BrandingWidget({
    super.key,
    required this.tenantConfig,
    this.showLogo = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showLogo) ...[
          _buildLogo(theme),
          const SizedBox(width: 12),
        ],
        Flexible(
          child: Text(
            tenantConfig.name,
            style: theme.textTheme.headlineMedium,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildLogo(ThemeData theme) {
    final logoUrl = tenantConfig.branding.logoUrl;

    if (logoUrl != null && logoUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          logoUrl,
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _buildFallbackIcon(theme),
        ),
      );
    }

    return _buildFallbackIcon(theme);
  }

  Widget _buildFallbackIcon(ThemeData theme) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        _iconForCommunityType(tenantConfig.communityType),
        color: theme.colorScheme.primary,
        size: 24,
      ),
    );
  }

  IconData _iconForCommunityType(CommunityType type) {
    return switch (type) {
      CommunityType.cluster => Icons.holiday_village,
      CommunityType.apartment => Icons.apartment,
      CommunityType.kampung => Icons.home_work,
    };
  }
}

/// Compact branding widget for use in app bars.
///
/// Shows only the community name with optional small logo.
class CompactBrandingWidget extends StatelessWidget {
  final TenantConfig tenantConfig;

  const CompactBrandingWidget({
    super.key,
    required this.tenantConfig,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final logoUrl = tenantConfig.branding.logoUrl;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (logoUrl != null && logoUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.network(
              logoUrl,
              width: 28,
              height: 28,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Icon(
                _iconForCommunityType(tenantConfig.communityType),
                color: theme.colorScheme.primary,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ] else ...[
          Icon(
            _iconForCommunityType(tenantConfig.communityType),
            color: theme.colorScheme.primary,
            size: 20,
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            tenantConfig.name,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ],
    );
  }

  IconData _iconForCommunityType(CommunityType type) {
    return switch (type) {
      CommunityType.cluster => Icons.holiday_village,
      CommunityType.apartment => Icons.apartment,
      CommunityType.kampung => Icons.home_work,
    };
  }
}
