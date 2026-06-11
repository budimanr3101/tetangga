import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/features/pengumuman/bloc/announcement_list_bloc.dart';
import 'package:tetangga_app/features/pengumuman/ui/edit_announcement_page.dart';
import 'package:tetangga_app/features/pengumuman/ui/widgets/announcement_card.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Modern list page for Official Announcements.
///
/// Features stat summary, priority filter chips, search, pull-to-refresh,
/// and premium card list. Admin sees elevated create button.
class AnnouncementListPage extends StatefulWidget {
  final bool isAdmin;
  final VoidCallback? onCreateTap;
  final void Function(String announcementId)? onAnnouncementTap;

   AnnouncementListPage({
    super.key,
    this.isAdmin = false,
    this.onCreateTap,
    this.onAnnouncementTap,
  });

  @override
  State<AnnouncementListPage> createState() => _AnnouncementListPageState();
}

class _AnnouncementListPageState extends State<AnnouncementListPage> {
  String _search = '';
  String? _priorityFilter;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title:  Text(
          'Pengumuman',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface, letterSpacing: 0.2),
        ),
        iconTheme:  IconThemeData(color: Theme.of(context).colorScheme.onSurface),
      ),
      body: BlocBuilder<AnnouncementListBloc, AnnouncementListState>(
        builder: (context, state) {
          if (state is AnnouncementsLoading) {
            return  Center(child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary));
          }

          if (state is AnnouncementsError) {
            return _buildEmpty('Gagal memuat', state.message, Icons.error_outline);
          }

          if (state is AnnouncementsLoaded) {
            final announcements = state.announcements;
            // Stats
            final total = announcements.length;
            final pinned = announcements.where((a) => a.isPinned).length;
            final unreadTotal = state.unreadIds.length;

            // Apply filters
            var filtered = announcements;
            if (_search.trim().isNotEmpty) {
              final q = _search.trim().toLowerCase();
              filtered = filtered.where((a) =>
                  a.title.toLowerCase().contains(q) ||
                  a.body.toLowerCase().contains(q) ||
                  a.authorName.toLowerCase().contains(q),
              ).toList();
            }
            if (_priorityFilter != null) {
              filtered = filtered.where((a) => a.priority.toJson() == _priorityFilter).toList();
            }

            if (announcements.isEmpty) {
              return _buildEmpty('Belum ada pengumuman', 'Pengumuman resmi akan muncul di sini.', Icons.campaign_outlined);
            }

            return RefreshIndicator(
              color: AppColors.primary,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              onRefresh: () async {
                context.read<AnnouncementListBloc>().add( RefreshAnnouncementsEvent());
              },
              child: CustomScrollView(
                physics:  AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Stats header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding:  EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Row(
                        children: [
                          _statCard(total.toString(), 'Total', AppColors.primary),
                           SizedBox(width: 8),
                          _statCard(pinned.toString(), 'Disematkan', AppColors.warning),
                           SizedBox(width: 8),
                          _statCard(unreadTotal.toString(), 'Belum Dibaca', AppColors.secondary),
                        ],
                      ),
                    ),
                  ),
                  // Search
                  SliverToBoxAdapter(
                    child: Padding(
                      padding:  EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Theme.of(context).dividerColor),
                        ),
                        child: TextField(
                          onChanged: (v) => setState(() => _search = v),
                          style:  TextStyle(fontSize: 15, color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w500),
                          decoration: InputDecoration(
                            hintText: 'Cari pengumuman...',
                            hintStyle:  TextStyle(color: Theme.of(context).hintColor, fontSize: 14),
                            prefixIcon:  Icon(Icons.search, size: 20, color: Theme.of(context).hintColor),
                            filled: true,
                            fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                            contentPadding:  EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                    ),
                  ),
                   SliverToBoxAdapter(child: SizedBox(height: 12)),
                  // Priority filter chips
                  SliverToBoxAdapter(
                    child: Padding(
                      padding:  EdgeInsets.symmetric(horizontal: 16),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _filterChip(null, 'Semua', Theme.of(context).colorScheme.onSurface),
                          _filterChip('normal', 'Normal', AppColors.primary),
                          _filterChip('important', 'Penting', AppColors.secondary),
                          _filterChip('urgent', 'Darurat', AppColors.error),
                        ],
                      ),
                    ),
                  ),
                   SliverToBoxAdapter(child: SizedBox(height: 12)),
                  // List
                  if (filtered.isEmpty)
                    SliverToBoxAdapter(
                      child: _buildEmpty('Tidak ditemukan', 'Coba ubah filter atau kata kunci.', Icons.search_off_outlined),
                    )
                  else
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => Padding(
                          padding:  EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                          child: AnnouncementCard(
                            announcement: filtered[i],
                            isUnread: state.unreadIds.contains(filtered[i].id),
                            showAdminActions: widget.isAdmin,
                            onTap: () => widget.onAnnouncementTap?.call(filtered[i].id),
                            onEdit: () => _onEdit(filtered[i]),
                            onTogglePin: () => _onTogglePin(filtered[i]),
                            onDelete: () => _onDelete(filtered[i]),
                          ),
                        ),
                        childCount: filtered.length,
                      ),
                    ),
                   SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            );
          }

          return  SizedBox.shrink();
        },
      ),
      floatingActionButton: widget.isAdmin
          ? FloatingActionButton.extended(
              onPressed: widget.onCreateTap,
              backgroundColor: AppColors.primary,
              elevation: 2,
              icon:  Icon(Icons.add, color: Colors.white, size: 20),
              label:  Text('Buat', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            )
          : null,
    );
  }

  Widget _statCard(String value, String label, Color color) {
    return Expanded(
      child: Container(
        padding:  EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
             SizedBox(height: 2),
            Text(label, style:  TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).hintColor)),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String? value, String label, Color color) {
    final selected = _priorityFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _priorityFilter = selected ? null : value),
      child: Container(
        padding:  EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.12)  : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? color  : Theme.of(context).dividerColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? color : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(String title, String subtitle, IconData icon) {
    return Padding(
      padding:  EdgeInsets.all(48),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).hintColor),
             SizedBox(height: 12),
            Text(title, style:  TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface)),
             SizedBox(height: 4),
            Text(subtitle, style:  TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Future<void> _onEdit(dynamic announcement) async {
    if (!mounted) return;
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditAnnouncementPage(announcement: announcement),
      ),
    );
    if (result == true && mounted) {
      context.read<AnnouncementListBloc>().add( RefreshAnnouncementsEvent());
    }
  }

  Future<void> _onTogglePin(dynamic announcement) async {
    final client = Supabase.instance.client;
    await client
        .from('pengumuman_announcements')
        .update({'is_pinned': !announcement.isPinned})
        .eq('id', announcement.id);
    if (mounted) {
      context.read<AnnouncementListBloc>().add( RefreshAnnouncementsEvent());
    }
  }

  Future<void> _onDelete(dynamic announcement) async {
    final client = Supabase.instance.client;
    await client.from('pengumuman_announcements').delete().eq('id', announcement.id);
    if (mounted) {
      context.read<AnnouncementListBloc>().add( RefreshAnnouncementsEvent());
    }
  }
}
