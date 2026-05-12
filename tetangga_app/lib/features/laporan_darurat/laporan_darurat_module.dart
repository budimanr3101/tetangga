import 'package:flutter/material.dart';

import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/modules/feature_module.dart';
import 'package:tetangga_app/core/modules/module_notification_type.dart';
import 'package:tetangga_app/core/modules/module_permission.dart';
import 'package:tetangga_app/features/laporan_darurat/laporan_darurat_page.dart';

/// Laporan Darurat (Emergency Reports) module.
///
/// Allows residents to report emergencies and admins to manage them.
/// Can be toggled on/off per tenant via admin panel.
class LaporanDaruratModule implements FeatureModule {
  CoreServices? _services;

  @override
  String get moduleId => 'laporan_darurat';

  @override
  String get displayName => 'Laporan Darurat';

  @override
  String get version => '1.0.0';

  @override
  List<String> get dependencies => [];

  @override
  IconData get icon => Icons.warning_amber_outlined;

  @override
  String get routePath => '/laporan-darurat';

  @override
  List<ModulePermission> get permissions => const [
        ModulePermission(
          permissionId: 'manage_reports',
          displayName: 'Kelola Laporan',
          description: 'Dapat memproses dan menyelesaikan laporan darurat',
          defaultRoles: ['admin', 'super_admin'],
        ),
      ];

  @override
  List<ModuleNotificationType> get notificationTypes => const [
        ModuleNotificationType(
          typeId: 'emergency_report',
          displayName: 'Laporan Darurat Baru',
          isEmergency: true,
        ),
      ];

  @override
  Future<void> initialize(CoreServices services) async {
    _services = services;
  }

  @override
  Widget buildRoot(BuildContext context) {
    final isAdmin = _services!.authContext.hasRole('admin') ||
        _services!.authContext.hasRole('super_admin') ||
        _services!.authContext.hasRole('security');
    return LaporanDaruratPage(isAdmin: isAdmin);
  }

  @override
  Future<void> dispose() async {
    _services = null;
  }
}
