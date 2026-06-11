import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/pengumuman/bloc/read_tracking_bloc.dart';
import 'package:tetangga_app/features/pengumuman/data/models/announcement_model.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Premium detail page for a single announcement.
///
/// Full glass-effect layout with attachments gallery, author card,
/// and admin read-tracking panel. Auto-marks as read on open.
class AnnouncementDetailPage extends StatefulWidget {
  final AnnouncementModel announcement;
  final bool isAdmin;

   AnnouncementDetailPage({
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
    if (widget.isAdmin) {
      context.read<ReadTrackingBloc>().add(LoadReadTrackingEvent(
            announcementId: widget.announcement.id,
            totalRecipients: widget.announcement.totalRecipients,
          ));
    }
    Future.delayed( Duration(milliseconds: 500), () {
      if (mounted) {
        context.read<ReadTrackingBloc>().add(MarkAsReadEvent(widget.announcement.id));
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
    final ann = widget.announcement;
    final imageAttachments = ann.attachments.where((a) => a.type == 'image' && a.url.isNotEmpty).toList();
    final fileAttachments = ann.attachments.where((a) => a.type != 'image').toList();

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title:  Text(
          'Detail Pengumuman',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface, letterSpacing: 0.2),
        ),
        iconTheme:  IconThemeData(color: Theme.of(context).colorScheme.onSurface),
      ),
      body: SingleChildScrollView(
        padding:  EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Priority badge
            Row(
              children: [
                Container(
                  padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _priorityColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _priorityColor.withValues(alpha: 0.25)),
                  ),
                  child: Text(
                    _priorityLabel,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _priorityColor, letterSpacing: 0.5),
                  ),
                ),
                if (ann.isPinned) ...[
                   SizedBox(width: 8),
                  Container(
                    padding:  EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.warning.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.push_pin, size: 10, color: AppColors.warning),
                         SizedBox(width: 4),
                        Text(
                          'DISEMATKAN',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.warning),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
             SizedBox(height: 14),
            // Title
            Text(
              ann.title,
              style:  TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface, letterSpacing: -0.3, height: 1.3),
            ),
             SizedBox(height: 12),
            // Author row
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary.withValues(alpha: 0.12),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.3), width: 1.5),
                  ),
                  child: Center(
                    child: Text(
                      ann.authorName.isNotEmpty ? ann.authorName[0].toUpperCase() : '?',
                      style:  TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primary),
                    ),
                  ),
                ),
                 SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ann.authorName, style:  TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface)),
                      Text(
                        _formatDate(ann.createdAt),
                        style:  TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
             SizedBox(height: 16),
            // Admin read tracking
            if (widget.isAdmin) _buildReadTrackingCard(),
            // Image gallery
            if (imageAttachments.isNotEmpty) ...[
               SizedBox(height: 16),
              _buildImageGallery(imageAttachments),
            ],
             SizedBox(height: 16),
            // Body
            Text(
              ann.body,
              style:  TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurface, height: 1.7),
            ),
            // File attachments
            if (fileAttachments.isNotEmpty) ...[
               SizedBox(height: 20),
               Text('Lampiran', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface)),
               SizedBox(height: 10),
              ...fileAttachments.map((a) => _buildFileAttachment(a.filename)),
            ],
             SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildReadTrackingCard() {
    return BlocBuilder<ReadTrackingBloc, ReadTrackingState>(
      builder: (context, state) {
        if (state is! ReadTrackingLoaded) return  SizedBox.shrink();
        final readCount = state.readCount;
        final unreadCount = state.unreadResidents.length;
        final totalCount = readCount + unreadCount;
        final pct = totalCount > 0 ? (readCount / totalCount * 100).round() : 0;

        return Container(
          padding:  EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: unreadCount == 0 ? AppColors.success.withValues(alpha: 0.12) : AppColors.primary.withValues(alpha: 0.12),
                      border: Border.all(
                        color: unreadCount == 0 ? AppColors.success.withValues(alpha: 0.3) : AppColors.primary.withValues(alpha: 0.3),
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.visibility_outlined,
                        size: 18,
                        color: unreadCount == 0 ? AppColors.success : AppColors.primary,
                      ),
                    ),
                  ),
                   SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$readCount dari $totalCount warga membaca',
                          style:  TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                        ),
                         SizedBox(height: 2),
                        Text(
                          unreadCount > 0 ? '$unreadCount belum membaca' : 'Semua sudah membaca!',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: unreadCount == 0 ? AppColors.success : Theme.of(context).hintColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (unreadCount > 0)
                    GestureDetector(
                      onTap: () => _showUnreadList(context, state.unreadResidents),
                      child: Container(
                        padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child:  Text('Lihat', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primary)),
                      ),
                    ),
                ],
              ),
               SizedBox(height: 10),
              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: totalCount > 0 ? readCount / totalCount : 0,
                  minHeight: 6,
                  backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation(unreadCount == 0 ? AppColors.success : AppColors.primary),
                ),
              ),
               SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: Text('$pct%', style:  TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Theme.of(context).hintColor)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildImageGallery(List<dynamic> images) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 200,
          child: PageView.builder(
            itemCount: images.length,
            controller: PageController(viewportFraction: 0.92),
            padEnds: false,
            itemBuilder: (_, i) => Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 8, right: i == images.length - 1 ? 0 : 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  images[i].url as String,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    child:  Center(child: Icon(Icons.broken_image_outlined, size: 40, color: Theme.of(context).hintColor)),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (images.length > 1) ...[
           SizedBox(height: 8),
          Center(
            child: Text(
              '${images.length} foto',
              style:  TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFileAttachment(String filename) {
    return Container(
      margin:  EdgeInsets.only(bottom: 8),
      padding:  EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child:  Icon(Icons.attach_file, size: 18, color: AppColors.primary),
          ),
           SizedBox(width: 12),
          Expanded(
            child: Text(
              filename,
              style:  TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  void _showUnreadList(BuildContext context, List<Map<String, dynamic>> unreadResidents) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration:  BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding:  EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(width: 36, height: 4, decoration: BoxDecoration(color: Theme.of(context).dividerColor, borderRadius: BorderRadius.circular(2))),
              ),
               SizedBox(height: 16),
              Row(
                children: [
                   Icon(Icons.person_off_outlined, size: 20, color: Theme.of(context).colorScheme.onSurfaceVariant),
                   SizedBox(width: 8),
                  Text(
                    'Belum Membaca (${unreadResidents.length})',
                    style:  TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
                  ),
                ],
              ),
               SizedBox(height: 12),
              if (unreadResidents.isEmpty)
                Container(
                  padding:  EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
                  ),
                  child:  Row(
                    children: [
                      Icon(Icons.check_circle, size: 18, color: AppColors.success),
                      SizedBox(width: 8),
                      Text('Semua warga sudah membaca!', style: TextStyle(fontSize: 14, color: AppColors.success, fontWeight: FontWeight.w600)),
                    ],
                  ),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.45),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: unreadResidents.length,
                    separatorBuilder: (_, _) =>  SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final resident = unreadResidents[i];
                      final avatarUrl = resident['avatar_url'] as String?;
                      final name = resident['display_name'] as String? ?? '?';
                      return Container(
                        padding:  EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.10),
                                shape: BoxShape.circle,
                                image: avatarUrl != null && avatarUrl.isNotEmpty
                                    ? DecorationImage(image: NetworkImage(avatarUrl), fit: BoxFit.cover)
                                    : null,
                              ),
                              child: avatarUrl == null || avatarUrl.isEmpty
                                  ? Center(
                                      child: Text(
                                        name[0].toUpperCase(),
                                        style:  TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary),
                                      ),
                                    )
                                  : null,
                            ),
                             SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name, style:  TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface)),
                                  Text(
                                    resident['unit_label'] as String? ?? '',
                                    style:  TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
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
      ),
    );
  }
}
