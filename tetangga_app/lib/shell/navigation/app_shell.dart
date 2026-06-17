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
  final otherModules = activeModules
      .where((m) => m.moduleId != 'lainnya')
      .toList();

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
    items.add(
      NavItem(
        label: terminology.resolve(lainnya.first.displayName),
        icon: lainnya.first.icon,
        activeIcon: lainnya.first.icon,
        routePath: lainnya.first.routePath,
      ),
    );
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

    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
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

/// Flat rounded navbar with active-tab bubble popping up above.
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
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Container(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 72,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: List.generate(navItems.length, (i) {
                return Expanded(
                  child: _NavItemWidget(
                    slot: _NavSlot(
                      index: i,
                      item: navItems[i],
                      isActive: i == currentIndex,
                      onTap: () => onSelect(i),
                    ),
                  ),
                );
              }),
            ),
          ),
          SizedBox(height: bottomPad),
        ],
      ),
    );
  }
}

class _NavSlot {
  final int index;
  final NavItem item;
  final bool isActive;
  final VoidCallback onTap;

  _NavSlot({
    required this.index,
    required this.item,
    required this.isActive,
    required this.onTap,
  });
}

class _NavItemWidget extends StatelessWidget {
  final _NavSlot slot;

  const _NavItemWidget({required this.slot});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeColor = AppColors.primary;
    final inactiveColor = theme.colorScheme.onSurfaceVariant.withValues(
      alpha: isDark ? 0.55 : 0.50,
    );

    return InkWell(
      onTap: slot.onTap,
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // Active bubble floating above the slot
          Align(
            alignment: Alignment.topCenter,
            child: Transform.translate(
              offset: const Offset(0, -30),
              child: _ActiveBubble(
                icon: slot.item.icon,
                isActive: slot.isActive,
              ),
            ),
          ),
          // Flat icon + label
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Flat icon: hidden when active (replaced by bubble)
                Container(
                  height: 28,
                  alignment: Alignment.center,
                  child: AnimatedOpacity(
                    opacity: slot.isActive ? 0.0 : 1.0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    child: Icon(slot.item.icon, size: 22, color: inactiveColor),
                  ),
                ),
                const SizedBox(height: 2),
                // Label
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: slot.isActive
                        ? FontWeight.w800
                        : FontWeight.w600,
                    color: slot.isActive ? activeColor : inactiveColor,
                    letterSpacing: 0.15,
                  ),
                  child: Text(
                    slot.item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bubble that pops up above the active tab.
/// White in dark mode, teal in light mode.
class _ActiveBubble extends StatelessWidget {
  final IconData icon;
  final bool isActive;

  const _ActiveBubble({required this.icon, required this.isActive});

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: isActive ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutBack,
      child: AnimatedOpacity(
        opacity: isActive ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary,
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.45),
                blurRadius: 18,
                spreadRadius: -2,
                offset: const Offset(0, 6),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 10,
                spreadRadius: -2,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 24),
        ),
      ),
    );
  }
}
