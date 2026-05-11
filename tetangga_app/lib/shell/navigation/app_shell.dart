import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:tetangga_app/core/modules/feature_module.dart';
import 'package:tetangga_app/core/modules/module_registry.dart';
import 'package:tetangga_app/core/tenant/tenant_config.dart';
import 'package:tetangga_app/core/tenant/terminology_resolver.dart';

/// Maximum number of items displayed in the bottom navigation bar.
///
/// If more modules are active, the last slot becomes "Lainnya" (overflow).
const int maxBottomNavItems = 5;

/// Navigation item model for the bottom navigation bar.
class NavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String routePath;

  const NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.routePath,
  });
}

/// Builds navigation items from active modules.
///
/// If the number of active modules exceeds [maxBottomNavItems] - 1,
/// the last slot becomes "Lainnya" (overflow menu).
/// Applies tenant terminology to navigation labels.
List<NavItem> buildNavItems({
  required List<FeatureModule> activeModules,
  required TerminologyResolver terminology,
}) {
  if (activeModules.isEmpty) {
    return [];
  }

  final maxDirect = maxBottomNavItems - 1; // Reserve last slot for overflow

  if (activeModules.length <= maxBottomNavItems) {
    // All modules fit in the bottom nav
    return activeModules.map((module) {
      return NavItem(
        label: terminology.resolve(module.displayName),
        icon: module.icon,
        activeIcon: module.icon,
        routePath: module.routePath,
      );
    }).toList();
  }

  // More modules than slots: show first (maxDirect) + overflow
  final directItems = activeModules.take(maxDirect).map((module) {
    return NavItem(
      label: terminology.resolve(module.displayName),
      icon: module.icon,
      activeIcon: module.icon,
      routePath: module.routePath,
    );
  }).toList();

  directItems.add(
    const NavItem(
      label: 'Lainnya',
      icon: Icons.more_horiz_outlined,
      activeIcon: Icons.more_horiz,
      routePath: '/lainnya',
    ),
  );

  return directItems;
}

/// The main application shell with bottom navigation.
///
/// Uses [StatefulNavigationShell] from go_router to maintain
/// state across navigation branches. Navigation items are built
/// dynamically from active modules via [ModuleRegistry].
class AppShell extends StatelessWidget {
  /// The navigation shell provided by go_router's StatefulShellRoute.
  final StatefulNavigationShell navigationShell;

  /// The module registry to query active modules from.
  final ModuleRegistry moduleRegistry;

  /// The current tenant configuration.
  final TenantConfig tenantConfig;

  const AppShell({
    super.key,
    required this.navigationShell,
    required this.moduleRegistry,
    required this.tenantConfig,
  });

  @override
  Widget build(BuildContext context) {
    final terminology = TerminologyResolver(tenantConfig.terminology);
    final activeModules = moduleRegistry.getActiveModules(tenantConfig);
    final navItems = buildNavItems(
      activeModules: activeModules,
      terminology: terminology,
    );

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: navItems.isNotEmpty
          ? NavigationBar(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: (index) {
                navigationShell.goBranch(
                  index,
                  initialLocation: index == navigationShell.currentIndex,
                );
              },
              destinations: navItems.map((item) {
                return NavigationDestination(
                  icon: Icon(item.icon),
                  selectedIcon: Icon(item.activeIcon),
                  label: item.label,
                );
              }).toList(),
            )
          : null,
    );
  }
}
