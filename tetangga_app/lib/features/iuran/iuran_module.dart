import 'package:flutter/material.dart';

import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/modules/feature_module.dart';
import 'package:tetangga_app/core/modules/module_notification_type.dart';
import 'package:tetangga_app/core/modules/module_permission.dart';
import 'package:tetangga_app/features/iuran/ui/iuran_simple_page.dart';

/// Iuran (Dues Dashboard) feature module.
///
/// Provides financial transparency for community dues:
/// - Category management (admin)
/// - Payment recording (admin)
/// - Personal payment status (resident)
/// - Community dashboard with aggregate stats
/// - Expenditure tracking and balance calculation
/// - Payment reminders
class IuranModule implements FeatureModule {
  CoreServices? _services;

  @override
  String get moduleId => 'iuran';

  @override
  String get displayName => 'Iuran';

  @override
  String get version => '1.0.0';

  @override
  List<String> get dependencies => [];

  @override
  IconData get icon => Icons.account_balance_wallet_outlined;

  /// Active icon for navigation (filled variant).
  IconData get activeIcon => Icons.account_balance_wallet;

  @override
  String get routePath => '/iuran';

  @override
  List<ModulePermission> get permissions => const [
        ModulePermission(
          permissionId: 'manage_categories',
          displayName: 'Kelola Kategori',
          description: 'Membuat dan mengelola kategori iuran',
          defaultRoles: ['admin', 'super_admin'],
        ),
        ModulePermission(
          permissionId: 'record_payment',
          displayName: 'Catat Pembayaran',
          description: 'Mencatat pembayaran iuran warga',
          defaultRoles: ['admin', 'super_admin'],
        ),
        ModulePermission(
          permissionId: 'view_all_payments',
          displayName: 'Lihat Semua Pembayaran',
          description: 'Melihat seluruh data pembayaran warga',
          defaultRoles: ['admin', 'super_admin'],
        ),
        ModulePermission(
          permissionId: 'send_reminder',
          displayName: 'Kirim Pengingat',
          description: 'Mengirim pengingat pembayaran ke warga',
          defaultRoles: ['admin', 'super_admin'],
        ),
      ];

  @override
  List<ModuleNotificationType> get notificationTypes => const [
        ModuleNotificationType(
          typeId: 'payment_reminder',
          displayName: 'Pengingat Pembayaran',
        ),
      ];

  @override
  Future<void> initialize(CoreServices services) async {
    _services = services;
  }

  @override
  Widget buildRoot(BuildContext context) {
    return IuranSimplePage(services: _services!);
  }

  @override
  Future<void> dispose() async {
    _services = null;
  }
}
