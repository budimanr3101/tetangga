import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/modules/feature_module.dart';
import 'package:tetangga_app/core/modules/module_notification_type.dart';
import 'package:tetangga_app/core/modules/module_permission.dart';
import 'package:tetangga_app/core/tenant/terminology_resolver.dart';
import 'package:tetangga_app/shell/navigation/app_shell.dart';

/// A minimal test module for navigation tests.
class _TestModule implements FeatureModule {
  @override
  final String moduleId;
  @override
  final String displayName;
  @override
  final IconData icon;
  @override
  final String routePath;

  _TestModule({
    required this.moduleId,
    required this.displayName,
    required this.icon,
    required this.routePath,
  });

  @override
  String get version => '1.0.0';
  @override
  List<String> get dependencies => [];
  @override
  List<ModulePermission> get permissions => [];
  @override
  List<ModuleNotificationType> get notificationTypes => [];

  @override
  Future<void> initialize(CoreServices services) async {}
  @override
  Widget buildRoot(BuildContext context) => const SizedBox();
  @override
  Future<void> dispose() async {}
}

void main() {
  group('buildNavItems', () {
    final terminology = const TerminologyResolver.empty();

    test('returns empty list for no modules', () {
      final items = buildNavItems(
        activeModules: [],
        terminology: terminology,
      );

      expect(items, isEmpty);
    });

    test('returns all modules when count <= maxBottomNavItems', () {
      final modules = List.generate(
        4,
        (i) => _TestModule(
          moduleId: 'mod_$i',
          displayName: 'Module $i',
          icon: Icons.home,
          routePath: '/mod-$i',
        ),
      );

      final items = buildNavItems(
        activeModules: modules,
        terminology: terminology,
      );

      expect(items.length, equals(4));
      expect(items[0].label, equals('Module 0'));
      expect(items[3].label, equals('Module 3'));
    });

    test('returns exactly maxBottomNavItems when modules == maxBottomNavItems', () {
      final modules = List.generate(
        maxBottomNavItems,
        (i) => _TestModule(
          moduleId: 'mod_$i',
          displayName: 'Module $i',
          icon: Icons.home,
          routePath: '/mod-$i',
        ),
      );

      final items = buildNavItems(
        activeModules: modules,
        terminology: terminology,
      );

      expect(items.length, equals(maxBottomNavItems));
    });

    test('adds overflow item when modules exceed maxBottomNavItems', () {
      final modules = List.generate(
        maxBottomNavItems + 2,
        (i) => _TestModule(
          moduleId: 'mod_$i',
          displayName: 'Module $i',
          icon: Icons.home,
          routePath: '/mod-$i',
        ),
      );

      final items = buildNavItems(
        activeModules: modules,
        terminology: terminology,
      );

      expect(items.length, equals(maxBottomNavItems));
      expect(items.last.label, equals('Lainnya'));
      expect(items.last.routePath, equals('/lainnya'));
    });

    test('overflow shows first (max-1) modules directly', () {
      final modules = List.generate(
        8,
        (i) => _TestModule(
          moduleId: 'mod_$i',
          displayName: 'Module $i',
          icon: Icons.home,
          routePath: '/mod-$i',
        ),
      );

      final items = buildNavItems(
        activeModules: modules,
        terminology: terminology,
      );

      // First 4 items are direct modules (maxBottomNavItems - 1 = 4)
      expect(items[0].label, equals('Module 0'));
      expect(items[1].label, equals('Module 1'));
      expect(items[2].label, equals('Module 2'));
      expect(items[3].label, equals('Module 3'));
      // Last item is overflow
      expect(items[4].label, equals('Lainnya'));
    });

    test('applies terminology to module labels', () {
      final terminology = const TerminologyResolver({
        'Beranda': 'Home',
        'Pengumuman': 'Announcements',
      });

      final modules = [
        _TestModule(
          moduleId: 'home',
          displayName: 'Beranda',
          icon: Icons.home,
          routePath: '/beranda',
        ),
        _TestModule(
          moduleId: 'announcements',
          displayName: 'Pengumuman',
          icon: Icons.campaign,
          routePath: '/pengumuman',
        ),
      ];

      final items = buildNavItems(
        activeModules: modules,
        terminology: terminology,
      );

      expect(items[0].label, equals('Home'));
      expect(items[1].label, equals('Announcements'));
    });

    test('preserves module route paths', () {
      final modules = [
        _TestModule(
          moduleId: 'papan_warga',
          displayName: 'Beranda',
          icon: Icons.home,
          routePath: '/papan-warga',
        ),
        _TestModule(
          moduleId: 'iuran',
          displayName: 'Iuran',
          icon: Icons.payments,
          routePath: '/iuran',
        ),
      ];

      final items = buildNavItems(
        activeModules: modules,
        terminology: terminology,
      );

      expect(items[0].routePath, equals('/papan-warga'));
      expect(items[1].routePath, equals('/iuran'));
    });
  });
}
