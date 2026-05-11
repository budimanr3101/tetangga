import 'package:flutter/material.dart';

import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/modules/feature_module.dart';
import 'package:tetangga_app/core/modules/module_notification_type.dart';
import 'package:tetangga_app/core/modules/module_permission.dart';
import 'package:tetangga_app/features/marketplace/marketplace_page.dart';

/// Marketplace (Dagangan) feature module — community buy/sell.
class MarketplaceModule implements FeatureModule {
  CoreServices? _services;

  @override
  String get moduleId => 'marketplace';

  @override
  String get displayName => 'Dagangan';

  @override
  String get version => '1.0.0';

  @override
  List<String> get dependencies => [];

  @override
  IconData get icon => Icons.storefront_outlined;

  IconData get activeIcon => Icons.storefront;

  @override
  String get routePath => '/dagangan';

  @override
  List<ModulePermission> get permissions => const [];

  @override
  List<ModuleNotificationType> get notificationTypes => const [];

  @override
  Future<void> initialize(CoreServices services) async {
    _services = services;
  }

  @override
  Widget buildRoot(BuildContext context) {
    return const MarketplacePage();
  }

  @override
  Future<void> dispose() async {
    _services = null;
  }
}
