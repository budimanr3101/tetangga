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

  const AnnouncementListPage({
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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Pengumuman',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: 0.2),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: BlocBuilder<AnnouncementListBloc, AnnouncementListState>(
        builder: (context, state) {
          if (state is AnnouncementsLoading) {
            return const Center(child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary));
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
              backgroundColor: AppColors.surface,
              onRefresh: () async {
                context.read<AnnouncementListBloc>().add(const RefreshAnnouncementsEvent());
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Stats header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Row(
                        children: [
                          _statCard(total.toString(), 'Total', AppColors.primary),
                          const SizedBox(width: 8),
                          _statCard(pinned.toString(), 'Disematkan', AppColors.warning),
                          const SizedBox(width: 8),
                          _statCard(unreadTotal.toString(), 'Belum Dibaca', AppColors.secondary),
                        ],
                      ),
                    ),
                  ),
                  // Search
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: TextField(
                          onChanged: (v) => setState(() => _search = v),
                          style: const TextStyle(fontSize: 15, color: AppColors.textPrimary, fontWeight: FontWeight.w500),
                          decoration: InputDecoration(
                            hintText: 'Cari pengumuman...',
                            hintStyle: const TextStyle(color: AppColors.textTertiary, fontSize: 14),
                            prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.textTertiary),
                            filled: true,
                            fillColor: AppColors.surface,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                  // Priority filter chips
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _filterChip(null, 'Semua', AppColors.textPrimary),
                          _filterChip('normal', 'Normal', AppColors.primary),
                          _filterChip('important', 'Penting', AppColors.secondary),
                          _filterChip('urgent', 'Darurat', AppColors.error),
                        ],
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                  // List
                  if (filtered.isEmpty)
                    SliverToBoxAdapter(
                      child: _buildEmpty('Tidak ditemukan', 'Coba ubah filter atau kata kunci.', Icons.search_off_outlined),
                    )
                  else
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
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
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
      floatingActionButton: widget.isAdmin
          ? FloatingActionButton.extended(
              onPressed: widget.onCreateTap,
              backgroundColor: AppColors.primary,
              elevation: 2,
              icon: const Icon(Icons.add, color: Colors.white, size: 20),
              label: const Text('Buat', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            )
          : null,
    );
  }

  Widget _statCard(String value, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.textTertiary)),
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.12) : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? color : AppColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? color : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(String title, String subtitle, IconData icon) {
    return Padding(
      padding: const EdgeInsets.all(48),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.textTertiary),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(fontSize: 14, color: AppColors.textSecondary), textAlign: TextAlign.center),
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
      context.read<AnnouncementListBloc>().add(const RefreshAnnouncementsEvent());
    }
  }

  Future<void> _onTogglePin(dynamic announcement) async {
    final client = Supabase.instance.client;
    await client
        .from('pengumuman_announcements')
        .update({'is_pinned': !announcement.isPinned})
        .eq('id', announcement.id);
    if (mounted) {
      context.read<AnnouncementListBloc>().add(const RefreshAnnouncementsEvent());
    }
  }

  Future<void> _onDelete(dynamic announcement) async {
    final client = Supabase.instance.client;
    await client.from('pengumuman_announcements').delete().eq('id', announcement.id);
    if (mounted) {
      context.read<AnnouncementListBloc>().add(const RefreshAnnouncementsEvent());
    }
  }
}
