import 'package:flutter/material.dart';

import 'package:tetangga_app/features/pengumuman/data/models/announcement_model.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Card widget displaying an announcement with priority color coding.
///
/// Shows a colored left border based on priority (teal/amber/red),
/// pin indicator, unread dot, title, body preview, and metadata.
class AnnouncementCard extends StatelessWidget {
  final AnnouncementModel announcement;
  final bool isUnread;
  final VoidCallback? onTap;
  final VoidCallback? onTogglePin;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;
  final bool showAdminActions;

  const AnnouncementCard({
    super.key,
    required this.announcement,
    this.isUnread = false,
    this.onTap,
    this.onTogglePin,
    this.onDelete,
    this.onEdit,
    this.showAdminActions = false,
  });

  Color get _priorityColor {
    switch (announcement.priority) {
      case AnnouncementPriority.normal:
        return AppColors.primary;
      case AnnouncementPriority.important:
        return AppColors.secondary;
      case AnnouncementPriority.urgent:
        return AppColors.error;
    }
  }

  String get _priorityLabel {
    switch (announcement.priority) {
      case AnnouncementPriority.normal:
        return 'PENGUMUMAN';
      case AnnouncementPriority.important:
        return 'PENTING';
      case AnnouncementPriority.urgent:
        return 'DARURAT';
    }
  }

  String? get _firstImageUrl {
    final imageAttachment = announcement.attachments
        .where((a) => a.type == 'image' && a.url.isNotEmpty)
        .firstOrNull;
    return imageAttachment?.url;
  }

  String _formatTimestamp(DateTime dateTime) {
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
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: _priorityColor,
                      width: 4,
                    ),
                  ),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Priority label + pin icon + admin menu
                    Row(
                      children: [
                        if (announcement.isPinned) ...[
                          const Text(
                            '📌',
                            style: TextStyle(fontSize: 12),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          _priorityLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: _priorityColor,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const Spacer(),
                        if (showAdminActions)
                          _buildAdminMenu(context),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Title + image thumbnail row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                announcement.title,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              // Body preview
                              Text(
                                announcement.body,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: AppColors.textSecondary,
                                  height: 1.5,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        // Image thumbnail if has attachments
                        if (_firstImageUrl != null) ...[
                          const SizedBox(width: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              _firstImageUrl!,
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 64, height: 64,
                                color: AppColors.surfaceVariant,
                                child: const Icon(Icons.image_outlined, size: 20, color: AppColors.textTertiary),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Timestamp + author
                    Text(
                      '${_formatTimestamp(announcement.createdAt)} · ${announcement.authorName}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Unread dot indicator
          if (isUnread && !showAdminActions)
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAdminMenu(BuildContext context) {
    return GestureDetector(
      onTap: () => _showActionSheet(context),
      behavior: HitTestBehavior.opaque,
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 4),
        child: Icon(
          Icons.more_horiz,
          size: 18,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  void _showActionSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              _sheetItem(
                ctx,
                icon: announcement.isPinned
                    ? Icons.push_pin_outlined
                    : Icons.push_pin,
                label: announcement.isPinned ? 'Lepas Sematan' : 'Sematkan',
                onTap: () {
                  Navigator.of(ctx).pop();
                  onTogglePin?.call();
                },
              ),
              _sheetItem(
                ctx,
                icon: Icons.edit_outlined,
                label: 'Edit Pengumuman',
                onTap: () {
                  Navigator.of(ctx).pop();
                  onEdit?.call();
                },
              ),
              _sheetItem(
                ctx,
                icon: Icons.delete_outline,
                label: 'Hapus Pengumuman',
                isDestructive: true,
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dctx) => AlertDialog(
                      backgroundColor: AppColors.surface,
                      title: const Text(
                        'Hapus Pengumuman?',
                        style: TextStyle(color: AppColors.textPrimary),
                      ),
                      content: const Text(
                        'Pengumuman akan dihapus permanen dan tidak bisa dikembalikan.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dctx).pop(false),
                          child: const Text('Batal'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(dctx).pop(true),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.error,
                          ),
                          child: const Text('Hapus'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    onDelete?.call();
                  }
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Widget _sheetItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    final color = isDestructive ? AppColors.error : AppColors.textPrimary;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
