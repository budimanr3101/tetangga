import 'package:flutter/material.dart';

import 'package:tetangga_app/features/pengumuman/data/models/announcement_model.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Premium card widget for an announcement with priority color coding.
///
/// Modern glass-effect card with colored accent bar, pinned badge,
/// unread indicator, thumbnail, and admin action menu.
class AnnouncementCard extends StatelessWidget {
  final AnnouncementModel announcement;
  final bool isUnread;
  final VoidCallback? onTap;
  final VoidCallback? onTogglePin;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;
  final bool showAdminActions;

   AnnouncementCard({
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
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit';
    if (diff.inHours < 24) return '${diff.inHours} jam';
    if (diff.inDays < 7) return '${diff.inDays} hari';
    return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isUnread ? AppColors.primary.withValues(alpha: 0.25)  : Theme.of(context).dividerColor,
                width: isUnread ? 1.5 : 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Accent bar
                    Container(width: 4, color: _priorityColor),
                    Expanded(
                      child: Padding(
                        padding:  EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Priority label + pin + admin menu
                            Row(
                              children: [
                                Container(
                                  padding:  EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: _priorityColor.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: _priorityColor.withValues(alpha: 0.2)),
                                  ),
                                  child: Text(
                                    _priorityLabel,
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _priorityColor, letterSpacing: 0.5),
                                  ),
                                ),
                                if (announcement.isPinned) ...[
                                   SizedBox(width: 6),
                                  Container(
                                    padding:  EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.warning.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.push_pin, size: 9, color: AppColors.warning),
                                         SizedBox(width: 3),
                                        Text(
                                          'DISEMATKAN',
                                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.warning, letterSpacing: 0.3),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                 Spacer(),
                                if (showAdminActions)
                                  GestureDetector(
                                    onTap: () => _showActionSheet(context),
                                    child: Container(
                                      padding:  EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child:  Icon(Icons.more_horiz, size: 16, color: Theme.of(context).hintColor),
                                    ),
                                  ),
                              ],
                            ),
                             SizedBox(height: 10),
                            // Title + thumbnail
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        announcement.title,
                                        style:  TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface, letterSpacing: -0.2),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                       SizedBox(height: 4),
                                      Text(
                                        announcement.body,
                                        style:  TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.5),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                if (_firstImageUrl != null) ...[
                                   SizedBox(width: 12),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.network(
                                      _firstImageUrl!,
                                      width: 64,
                                      height: 64,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => Container(
                                        width: 64,
                                        height: 64,
                                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                        child:  Icon(Icons.image_outlined, size: 20, color: Theme.of(context).hintColor),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                             SizedBox(height: 10),
                            // Footer
                            Row(
                              children: [
                                Icon(Icons.schedule_outlined, size: 12, color: Theme.of(context).hintColor),
                                 SizedBox(width: 4),
                                Text(
                                  _formatTimestamp(announcement.createdAt),
                                  style:  TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).hintColor),
                                ),
                                 SizedBox(width: 8),
                                Container(
                                  width: 3,
                                  height: 3,
                                  decoration:  BoxDecoration(shape: BoxShape.circle, color: Theme.of(context).hintColor),
                                ),
                                 SizedBox(width: 8),
                                Text(
                                  announcement.authorName,
                                  style:  TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).hintColor),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Unread dot
          if (isUnread && !showAdminActions)
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                width: 8,
                height: 8,
                decoration:  BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
              ),
            ),
        ],
      ),
    );
  }

  void _showActionSheet(BuildContext ctx) {
    showModalBottomSheet<void>(
      context: ctx,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return SafeArea(
          child: Container(
            decoration:  BoxDecoration(
              color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding:  EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(width: 36, height: 4, decoration: BoxDecoration(color: Theme.of(ctx).dividerColor, borderRadius: BorderRadius.circular(2))),
                ),
                 SizedBox(height: 16),
                Text(
                  announcement.title,
                  style:  TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Theme.of(ctx).colorScheme.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                 SizedBox(height: 12),
                _actionTile(
                  icon: announcement.isPinned ? Icons.push_pin_outlined : Icons.push_pin,
                  label: announcement.isPinned ? 'Lepas Sematan' : 'Sematkan',
                  color: AppColors.primary,
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    onTogglePin?.call();
                  },
                ),
                _actionTile(
                  icon: Icons.edit_outlined,
                  label: 'Edit Pengumuman',
                  color: AppColors.primary,
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    onEdit?.call();
                  },
                ),
                _actionTile(
                  icon: Icons.delete_outline,
                  label: 'Hapus Pengumuman',
                  color: AppColors.error,
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    final confirmed = await showDialog<bool>(
                      context: ctx,
                      builder: (dctx) => AlertDialog(
                        backgroundColor: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        title:  Text('Hapus Pengumuman?', style: TextStyle(color: Theme.of(ctx).colorScheme.onSurface, fontWeight: FontWeight.w700)),
                        content:  Text('Pengumuman akan dihapus permanen.', style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
                        actions: [
                          TextButton(onPressed: () => Navigator.of(dctx).pop(false), child:  Text('Batal')),
                          FilledButton(
                            onPressed: () => Navigator.of(dctx).pop(true),
                            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                            child:  Text('Hapus'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) onDelete?.call();
                  },
                ),
                 SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _actionTile({required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin:  EdgeInsets.only(bottom: 6),
        padding:  EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.12)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
             SizedBox(width: 12),
            Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color)),
             Spacer(),
            Icon(Icons.chevron_right, size: 18, color: color.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }
}
