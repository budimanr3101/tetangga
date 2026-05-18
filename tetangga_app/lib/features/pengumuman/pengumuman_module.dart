import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/modules/feature_module.dart';
import 'package:tetangga_app/core/modules/module_notification_type.dart';
import 'package:tetangga_app/core/modules/module_permission.dart';
import 'package:tetangga_app/features/pengumuman/bloc/announcement_list_bloc.dart';
import 'package:tetangga_app/features/pengumuman/bloc/read_tracking_bloc.dart';
import 'package:tetangga_app/features/pengumuman/data/announcement_repository.dart';
import 'package:tetangga_app/features/pengumuman/data/read_receipt_repository.dart';
import 'package:tetangga_app/features/pengumuman/ui/announcement_detail_page.dart';
import 'package:tetangga_app/features/pengumuman/ui/announcement_list_page.dart';
import 'package:tetangga_app/features/pengumuman/ui/create_announcement_page.dart';

/// Pengumuman Resmi (Official Announcements) feature module.
///
/// Provides official announcement management for RT/RW administrators
/// with priority levels, pinning, read tracking, and push notifications.
class PengumumanModule implements FeatureModule {
  CoreServices? _services;

  @override
  String get moduleId => 'pengumuman';

  @override
  String get displayName => 'Pengumuman';

  @override
  String get version => '1.0.0';

  @override
  List<String> get dependencies => [];

  @override
  IconData get icon => Icons.campaign_outlined;

  /// Active icon for navigation (filled variant).
  IconData get activeIcon => Icons.campaign;

  @override
  String get routePath => '/pengumuman';

  @override
  List<ModulePermission> get permissions => const [
        ModulePermission(
          permissionId: 'create_announcement',
          displayName: 'Buat Pengumuman',
          description: 'Membuat pengumuman resmi baru',
          defaultRoles: ['admin', 'super_admin'],
        ),
        ModulePermission(
          permissionId: 'pin_announcement',
          displayName: 'Sematkan Pengumuman',
          description: 'Menyematkan pengumuman di posisi teratas',
          defaultRoles: ['admin', 'super_admin'],
        ),
        ModulePermission(
          permissionId: 'delete_announcement',
          displayName: 'Hapus Pengumuman',
          description: 'Menghapus pengumuman resmi',
          defaultRoles: ['admin', 'super_admin'],
        ),
      ];

  @override
  List<ModuleNotificationType> get notificationTypes => const [
        ModuleNotificationType(
          typeId: 'new_announcement',
          displayName: 'Pengumuman Baru',
        ),
        ModuleNotificationType(
          typeId: 'urgent_announcement',
          displayName: 'Pengumuman Darurat',
          isEmergency: true,
        ),
      ];

  @override
  Future<void> initialize(CoreServices services) async {
    _services = services;
  }

  @override
  Widget buildRoot(BuildContext context) {
    final services = _services!;
    final repository = AnnouncementRepository(services.supabase);
    final isAdmin = services.authContext.hasRole('admin') ||
        services.authContext.hasRole('super_admin');

    return BlocProvider(
      create: (_) => AnnouncementListBloc(repository: repository)
        ..add(const LoadAnnouncementsEvent()),
      child: Builder(
        builder: (context) => AnnouncementListPage(
          isAdmin: isAdmin,
          onAnnouncementTap: (announcementId) {
            final state = context.read<AnnouncementListBloc>().state;
            if (state is AnnouncementsLoaded) {
              final announcement = state.announcements
                  .where((a) => a.id == announcementId)
                  .firstOrNull;
              if (announcement != null) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BlocProvider(
                      create: (_) => ReadTrackingBloc(
                        repository: ReadReceiptRepository(Supabase.instance.client),
                      ),
                      child: AnnouncementDetailPage(
                        announcement: announcement,
                        isAdmin: isAdmin,
                      ),
                    ),
                  ),
                );
              }
            }
          },
          onCreateTap: () async {
            final result = await Navigator.of(context).push<bool>(
              MaterialPageRoute(builder: (_) => const CreateAnnouncementPage()),
            );
            if (result == true && context.mounted) {
              context.read<AnnouncementListBloc>().add(const RefreshAnnouncementsEvent());
            }
          },
        ),
      ),
    );
  }

  @override
  Future<void> dispose() async {
    _services = null;
  }
}
