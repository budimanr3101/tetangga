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
    // Mark as read on open
    context
        .read<ReadTrackingBloc>()
        .add(MarkAsReadEvent(widget.announcement.id));

    // Load read tracking data for admins
    if (widget.isAdmin) {
      context.read<ReadTrackingBloc>().add(LoadReadTrackingEvent(
            announcementId: widget.announcement.id,
            totalRecipients: widget.announcement.totalRecipients,
          ));
    }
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
            // Attachments
            if (announcement.attachments.isNotEmpty) ...[
              const SizedBox(height: 24),
              const Text(
                'Lampiran',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ...announcement.attachments.map(
                (attachment) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.attach_file,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            attachment.filename,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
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

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.visibility,
                size: 20,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Dibaca ${state.readCount}/${state.totalRecipients} warga (${state.percentage.toStringAsFixed(0)}%)',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _showUnreadList(context, state.unreadResidents),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  constraints: const BoxConstraints(minHeight: 44),
                  child: const Text(
                    'Lihat',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Belum Membaca',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              if (unreadResidents.isEmpty)
                const Text(
                  'Semua warga sudah membaca pengumuman ini.',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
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
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final resident = unreadResidents[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          resident['display_name'] as String? ?? '-',
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          resident['unit_label'] as String? ?? '',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
