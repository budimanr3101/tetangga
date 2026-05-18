import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/features/pengumuman/bloc/announcement_list_bloc.dart';
import 'package:tetangga_app/features/pengumuman/ui/edit_announcement_page.dart';
import 'package:tetangga_app/features/pengumuman/ui/widgets/announcement_card.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Main page for the Pengumuman (Official Announcements) module.
///
/// Displays a list of announcements with pinned items at top,
/// priority color coding, unread indicators, and pull-to-refresh.
/// Admin/super_admin users see a FAB to create new announcements.
class AnnouncementListPage extends StatelessWidget {
  final bool isAdmin;
  final VoidCallback? onCreateTap;
  final void Function(String announcementId)? onAnnouncementTap;

  const AnnouncementListPage({
    super.key,
    this.isAdmin = false,
    this.onCreateTap,
    this.onAnnouncementTap,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(
        title: const Text('Pengumuman'),
      ),
      body: BlocBuilder<AnnouncementListBloc, AnnouncementListState>(
        builder: (context, state) {
          if (state is AnnouncementsLoading) {
            return const Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            );
          }

          if (state is AnnouncementsError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 48,
                    color: AppColors.textTertiary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    state.message,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          if (state is AnnouncementsLoaded) {
            if (state.announcements.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.campaign_outlined,
                      size: 48,
                      color: AppColors.textTertiary,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Belum ada pengumuman',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Pengumuman resmi akan muncul di sini.',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }

            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async {
                context
                    .read<AnnouncementListBloc>()
                    .add(const RefreshAnnouncementsEvent());
              },
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: state.announcements.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final announcement = state.announcements[index];
                  final isUnread =
                      state.unreadIds.contains(announcement.id);

                  return AnnouncementCard(
                    announcement: announcement,
                    isUnread: isUnread,
                    showAdminActions: isAdmin,
                    onTap: () =>
                        onAnnouncementTap?.call(announcement.id),
                    onEdit: () async {
                      final result = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => EditAnnouncementPage(announcement: announcement),
                        ),
                      );
                      if (result == true && context.mounted) {
                        context.read<AnnouncementListBloc>().add(const RefreshAnnouncementsEvent());
                      }
                    },
                    onTogglePin: () async {
                      final client = Supabase.instance.client;
                      await client
                          .from('pengumuman_announcements')
                          .update({'is_pinned': !announcement.isPinned})
                          .eq('id', announcement.id);
                      if (context.mounted) {
                        context
                            .read<AnnouncementListBloc>()
                            .add(const RefreshAnnouncementsEvent());
                      }
                    },
                    onDelete: () async {
                      final client = Supabase.instance.client;
                      await client
                          .from('pengumuman_announcements')
                          .delete()
                          .eq('id', announcement.id);
                      if (context.mounted) {
                        context
                            .read<AnnouncementListBloc>()
                            .add(const RefreshAnnouncementsEvent());
                      }
                    },
                  );
                },
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton(
              onPressed: onCreateTap,
              backgroundColor: AppColors.primary,
              shape: const CircleBorder(),
              child: const Icon(Icons.add, color: AppColors.onPrimary, size: 28),
            )
          : null,
    );
  }
}
