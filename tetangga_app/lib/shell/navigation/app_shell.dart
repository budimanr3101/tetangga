import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:tetangga_app/core/modules/feature_module.dart';
import 'package:tetangga_app/core/modules/module_registry.dart';
import 'package:tetangga_app/core/tenant/tenant_config.dart';
import 'package:tetangga_app/core/tenant/terminology_resolver.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';
import 'package:tetangga_app/shell/widgets/ambient_background.dart';

const int maxBottomNavItems = 5;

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

List<NavItem> buildNavItems({
  required List<FeatureModule> activeModules,
  required TerminologyResolver terminology,
}) {
  if (activeModules.isEmpty) return [];

  final lainnya = activeModules.where((m) => m.moduleId == 'lainnya').toList();
  final otherModules = activeModules.where((m) => m.moduleId != 'lainnya').toList();

  final maxOtherSlots = maxBottomNavItems - 1;
  final displayModules = otherModules.take(maxOtherSlots).toList();

  final items = displayModules.map((module) {
    return NavItem(
      label: terminology.resolve(module.displayName),
      icon: module.icon,
      activeIcon: module.icon,
      routePath: module.routePath,
    );
  }).toList();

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

class AppShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;
  final ModuleRegistry moduleRegistry;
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
      body: AmbientBackground(child: navigationShell),
      bottomNavigationBar: navItems.isNotEmpty
          ? _BottomNav(
              navItems: navItems,
              currentIndex: navigationShell.currentIndex,
              onSelect: (index) {
                navigationShell.goBranch(
                  index,
                  initialLocation: index == navigationShell.currentIndex,
                );
              },
            )
          : null,
    );
  }
}

/// Dark, flat bottom navigation bar that blends into the black background.
class _BottomNav extends StatelessWidget {
  final List<NavItem> navItems;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  const _BottomNav({
    required this.navItems,
    required this.currentIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: NavigationBar(
            selectedIndex: currentIndex,
            onDestinationSelected: onSelect,
            animationDuration: const Duration(milliseconds: 300),
            backgroundColor: Colors.transparent,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            shadowColor: Colors.transparent,
            indicatorColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            indicatorShape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
            height: 64,
            destinations: navItems.map((item) {
              final isActive = currentIndex == navItems.indexOf(item);
              return NavigationDestination(
                icon: Icon(
                  item.icon,
                  size: 24,
                  color: isActive
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).hintColor.withValues(alpha: 0.7),
                ),
                selectedIcon: Icon(
                  item.activeIcon,
                  size: 24,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                label: item.label,
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
