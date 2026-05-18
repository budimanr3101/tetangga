import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/pengumuman/bloc/read_tracking_bloc.dart';
import 'package:tetangga_app/features/pengumuman/data/models/announcement_model.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Full detail page for a single announcement.
///
/// Displays the complete announcement content, attachments, author info,
/// and timestamp. On open, marks the announcement as read.
/// For admins, shows read count/percentage and a button to view unread list.
class AnnouncementDetailPage extends StatefulWidget {
  final AnnouncementModel announcement;
  final bool isAdmin;

  const AnnouncementDetailPage({
    super.key,
    required this.announcement,
    this.isAdmin = false,
  });

  @override
  State<AnnouncementDetailPage> createState() => _AnnouncementDetailPageState();
}

class _AnnouncementDetailPageState extends State<AnnouncementDetailPage> {
  @override
  void initState() {
    super.initState();

    // Load read tracking data for admins FIRST (before marking as read)
    if (widget.isAdmin) {
      context.read<ReadTrackingBloc>().add(LoadReadTrackingEvent(
            announcementId: widget.announcement.id,
            totalRecipients: widget.announcement.totalRecipients,
          ));
    }

    // Mark as read AFTER loading tracking (delayed to not affect unread count)
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        context
            .read<ReadTrackingBloc>()
            .add(MarkAsReadEvent(widget.announcement.id));
      }
    });
  }

  Color get _priorityColor {
    switch (widget.announcement.priority) {
      case AnnouncementPriority.normal:
        return AppColors.primary;
      case AnnouncementPriority.important:
        return AppColors.secondary;
      case AnnouncementPriority.urgent:
        return AppColors.error;
    }
  }

  String get _priorityLabel {
    switch (widget.announcement.priority) {
      case AnnouncementPriority.normal:
        return 'PENGUMUMAN';
      case AnnouncementPriority.important:
        return 'PENTING';
      case AnnouncementPriority.urgent:
        return 'DARURAT';
    }
  }

  String _formatDate(DateTime dateTime) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);

    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
  }

  @override
  Widget build(BuildContext context) {
    final announcement = widget.announcement;

    return Scaffold(
      
      appBar: AppBar(
        title: const Text('Detail Pengumuman'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Priority label
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _priorityColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                _priorityLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _priorityColor,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Title
            Text(
              announcement.title,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 8),
            // Author + timestamp
            Text(
              '${announcement.authorName} · ${_formatDate(announcement.createdAt)}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            // Admin read tracking badge
            if (widget.isAdmin) _buildReadTrackingBadge(),
            // Attachments (images shown before body text)
            if (announcement.attachments.isNotEmpty) ...[
              const SizedBox(height: 16),
              ...announcement.attachments.map(
                (attachment) {
                  // Show images inline — full width, natural aspect ratio
                  if (attachment.type == 'image' && attachment.url.isNotEmpty) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          attachment.url,
                          width: double.infinity,
                          fit: BoxFit.fitWidth,
                          errorBuilder: (_, __, ___) => Container(
                            height: 120,
                            color: AppColors.surfaceVariant,
                            child: const Center(child: Icon(Icons.broken_image_outlined, color: AppColors.textTertiary)),
                          ),
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ],
            const SizedBox(height: 16),
            // Body
            Text(
              announcement.body,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w400,
                color: AppColors.textPrimary,
                height: 1.5,
              ),
            ),
            // Non-image attachments
            if (announcement.attachments.any((a) => a.type != 'image')) ...[
              const SizedBox(height: 16),
              const Text('Lampiran', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              ...announcement.attachments.where((a) => a.type != 'image').map(
                (attachment) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(8)),
                    child: Row(children: [
                      const Icon(Icons.attach_file, size: 20, color: AppColors.textSecondary),
                      const SizedBox(width: 8),
                      Expanded(child: Text(attachment.filename, style: const TextStyle(fontSize: 14, color: AppColors.textPrimary), overflow: TextOverflow.ellipsis)),
                    ]),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildReadTrackingBadge() {
    return BlocBuilder<ReadTrackingBloc, ReadTrackingState>(
      builder: (context, state) {
        if (state is! ReadTrackingLoaded) {
          return const SizedBox.shrink();
        }

        final readCount = state.readCount;
        final unreadCount = state.unreadResidents.length;
        final totalCount = readCount + unreadCount;

        return Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(top: 16),
          decoration: BoxDecoration(
            color: AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                Icons.visibility,
                size: 20,
                color: totalCount > 0 && unreadCount == 0 ? AppColors.success : AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$readCount dari $totalCount warga sudah membaca',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                    ),
                    if (unreadCount > 0)
                      Text(
                        '$unreadCount belum membaca',
                        style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                      ),
                  ],
                ),
              ),
              if (unreadCount > 0)
                GestureDetector(
                  onTap: () => _showUnreadList(context, state.unreadResidents),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Lihat',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primary),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _showUnreadList(
    BuildContext context,
    List<Map<String, dynamic>> unreadResidents,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(Icons.person_outline, size: 20, color: AppColors.textSecondary),
                    const SizedBox(width: 8),
                    Text(
                      'Belum Membaca (${unreadResidents.length})',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (unreadResidents.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.check_circle, size: 18, color: AppColors.success),
                        SizedBox(width: 8),
                        Text('Semua warga sudah membaca!', style: TextStyle(fontSize: 14, color: AppColors.success, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.4,
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: unreadResidents.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final resident = unreadResidents[index];
                        final avatarUrl = resident['avatar_url'] as String?;
                        final name = resident['display_name'] as String? ?? '?';
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              // Avatar with photo or initial
                              Container(
                                width: 36, height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.1),
                                  shape: BoxShape.circle,
                                  image: avatarUrl != null && avatarUrl.isNotEmpty
                                      ? DecorationImage(image: NetworkImage(avatarUrl), fit: BoxFit.cover)
                                      : null,
                                ),
                                child: avatarUrl == null || avatarUrl.isEmpty
                                    ? Center(
                                        child: Text(
                                          name[0].toUpperCase(),
                                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary),
                                        ),
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                                    ),
                                    Text(
                                      resident['unit_label'] as String? ?? '',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
