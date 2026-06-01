import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:tetangga_app/core/modules/feature_module.dart';
import 'package:tetangga_app/core/modules/module_registry.dart';
import 'package:tetangga_app/core/tenant/tenant_config.dart';
import 'package:tetangga_app/core/tenant/terminology_resolver.dart';
import 'package:tetangga_app/shell/widgets/ambient_background.dart';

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

  // Separate 'lainnya' from other modules — it always goes last
  final lainnya = activeModules.where((m) => m.moduleId == 'lainnya').toList();
  final otherModules = activeModules.where((m) => m.moduleId != 'lainnya').toList();

  // Max slots for non-lainnya modules (reserve 1 for lainnya)
  final maxOtherSlots = maxBottomNavItems - 1; // 4 slots for feature modules

  final displayModules = otherModules.take(maxOtherSlots).toList();

  final items = displayModules.map((module) {
    return NavItem(
      label: terminology.resolve(module.displayName),
      icon: module.icon,
      activeIcon: module.icon,
      routePath: module.routePath,
    );
  }).toList();

  // Always add 'lainnya' as the last item
  if (lainnya.isNotEmpty) {
    items.add(NavItem(
      label: terminology.resolve(lainnya.first.displayName),
      icon: lainnya.first.icon,
      activeIcon: lainnya.first.icon,
      routePath: lainnya.first.routePath,
    ));
  }

  return items;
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
    final activeModules = moduleRegistry.activeModules;
    final navItems = buildNavItems(
      activeModules: activeModules,
      terminology: terminology,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      // The ambient gradient is painted once, behind the whole shell. Only the
      // tab-root pages are made transparent (in app_router's branch builders)
      // so the gradient shows through. Pushed detail pages keep the solid
      // theme background, so their slide-in transitions never reveal the page
      // underneath (no ghosting).
      body: AmbientBackground(child: navigationShell),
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
