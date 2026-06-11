import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/notifications/notification_helper.dart';
import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/features/papan_warga/ui/image_viewer_page.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Detail page for a laporan darurat with timeline view.
///
/// Now a StatefulWidget that reloads data after actions to prevent
/// stale state (e.g., resolving multiple times).
class LaporanDetailPage extends StatefulWidget {
  final Map<String, dynamic> report;
  final bool isAdmin;
  final void Function(Map<String, dynamic> report)? onRespond;

   LaporanDetailPage({
    super.key,
    required this.report,
    this.isAdmin = false,
    this.onRespond,
  });

  @override
  State<LaporanDetailPage> createState() => _LaporanDetailPageState();
}

class _LaporanDetailPageState extends State<LaporanDetailPage> {
  late Map<String, dynamic> _report;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _report = widget.report;
  }

  /// Reload report data from database to get latest status.
  Future<void> _refreshReport() async {
    setState(() => _isLoading = true);
    try {
      final response = await Supabase.instance.client
          .from('laporan_darurat')
          .select('*, profiles!reporter_id(display_name, unit_label)')
          .eq('id', _report['id'])
          .single();
      if (mounted) {
        setState(() {
          _report = response;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Check if current user can respond/resolve (admin/super_admin/security, NOT the reporter)
  bool get _canRespond {
    if (!widget.isAdmin) return false;
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;
    final reporterId = _report['reporter_id'] as String?;
    // Reporter cannot resolve their own report
    return currentUserId != reporterId;
  }

  @override
  Widget build(BuildContext context) {
    final category = _report['category'] as String;
    final description = _report['description'] as String;
    final status = _report['status'] as String;
    final createdAt = DateTime.parse(_report['created_at'] as String);
    final profile = _report['profiles'] as Map<String, dynamic>?;
    final reporterName = profile?['display_name'] as String? ?? 'Anonim';
    final location = _report['location_text'] as String? ?? '';
    final images = List<String>.from(_report['images'] ?? []);
    final responseNote = _report['response_note'] as String?;
    final responseImages = List<String>.from(_report['response_images'] ?? []);
    final resolvedAt = _report['resolved_at'] != null
        ? DateTime.parse(_report['resolved_at'] as String)
        : null;

    return Scaffold(
      appBar: AppBar(title:  Text('Detail Laporan')),
      body: _isLoading
          ?  Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
          : Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _refreshReport,
                    color: AppColors.primary,
                    child: SingleChildScrollView(
                      physics:  AlwaysScrollableScrollPhysics(),
                      padding:  EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Status banner if resolved
                          if (status == 'selesai')
                            Container(
                              width: double.infinity,
                              padding:  EdgeInsets.all(12),
                              margin:  EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                color: AppColors.success.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
                              ),
                              child:  Row(
                                children: [
                                  Icon(Icons.check_circle, size: 18, color: AppColors.success),
                                  SizedBox(width: 8),
                                  Text('Laporan ini sudah diselesaikan',
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.success)),
                                ],
                              ),
                            ),
                          // Report header card
                          Container(
                            padding:  EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(_categoryIcon(category), size: 22, color: AppColors.error),
                                     SizedBox(width: 8),
                                    Text(category.toUpperCase(),
                                        style:  TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.error, letterSpacing: 0.5)),
                                  ],
                                ),
                                 SizedBox(height: 10),
                                Text(description, style:  TextStyle(fontSize: 15, color: Theme.of(context).colorScheme.onSurface, height: 1.5)),
                                if (location.isNotEmpty) ...[
                                   SizedBox(height: 8),
                                  Row(children: [
                                     Icon(Icons.location_on_outlined, size: 14, color: Theme.of(context).hintColor),
                                     SizedBox(width: 4),
                                    Text(location, style:  TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                                  ]),
                                ],
                                if (images.isNotEmpty) ...[
                                   SizedBox(height: 12),
                                  SizedBox(
                                    height: 100,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: images.length,
                                      separatorBuilder: (_, __) =>  SizedBox(width: 8),
                                      itemBuilder: (_, i) => GestureDetector(
                                        onTap: () => openImageViewer(
                                          context,
                                          images: images,
                                          initialIndex: i,
                                          heroPrefix: 'laporan-${_report['id']}',
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(10),
                                          child: Hero(
                                            tag: 'laporan-${_report['id']}-$i',
                                            child: Image.network(images[i], width: 100, height: 100, fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) => Container(width: 100, height: 100, color: Theme.of(context).colorScheme.surfaceContainerHighest)),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                 SizedBox(height: 10),
                                Text('Dilaporkan oleh $reporterName', style:  TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                              ],
                            ),
                          ),
                           SizedBox(height: 24),
                          // Timeline
                           Text('Timeline', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface)),
                           SizedBox(height: 16),
                          _TimelineStep(
                            isFirst: true,
                            isLast: status == 'dilaporkan',
                            isActive: true,
                            color: AppColors.error,
                            title: 'Dilaporkan',
                            subtitle: _formatDateTime(createdAt),
                            description: 'Laporan diterima dari $reporterName',
                          ),
                          if (status == 'diproses' || status == 'selesai')
                            _TimelineStep(
                              isFirst: false,
                              isLast: status == 'diproses',
                              isActive: true,
                              color: AppColors.secondary,
                              title: 'Sedang Diproses',
                              subtitle: responseNote != null ? 'Ditanggapi' : '',
                              description: responseNote ?? 'Sedang ditindaklanjuti',
                              images: status == 'diproses' ? responseImages : [],
                            )
                          else
                            _TimelineStep(
                              isFirst: false,
                              isLast: true,
                              isActive: false,
                              color: Theme.of(context).hintColor,
                              title: 'Menunggu Tanggapan',
                              subtitle: '',
                              description: 'Belum ada tindakan',
                            ),
                          if (status == 'selesai')
                            _TimelineStep(
                              isFirst: false,
                              isLast: true,
                              isActive: true,
                              color: AppColors.success,
                              title: 'Selesai',
                              subtitle: resolvedAt != null ? _formatDateTime(resolvedAt) : '',
                              description: responseNote ?? 'Laporan telah diselesaikan',
                              images: responseImages,
                            )
                          else if (status == 'diproses')
                            _TimelineStep(
                              isFirst: false,
                              isLast: true,
                              isActive: false,
                              color: Theme.of(context).hintColor,
                              title: 'Menunggu Penyelesaian',
                              subtitle: '',
                              description: 'Proses masih berjalan',
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Response button (admin/security only, NOT reporter, and NOT already resolved)
                if (_canRespond && status != 'selesai')
                  Padding(
                    padding:  EdgeInsets.fromLTRB(16, 8, 16, 24),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: () async {
                          if (widget.onRespond != null) {
                            widget.onRespond!.call(_report);
                          } else {
                            // Handle response inline when no callback provided (e.g., from notifications)
                            await _showInlineResponseForm(context, status);
                          }
                          await Future.delayed( Duration(milliseconds: 500));
                          await _refreshReport();
                        },
                        icon: Icon(status == 'dilaporkan' ? Icons.reply : Icons.check_circle_outline, size: 18),
                        label: Text(
                          status == 'dilaporkan' ? 'Tanggapi Laporan' : 'Selesaikan Laporan',
                          style:  TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: status == 'dilaporkan' ? AppColors.primary : AppColors.success,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _showInlineResponseForm(BuildContext context, String currentStatus) async {
    final newStatus = currentStatus == 'dilaporkan' ? 'diproses' : 'selesai';
    final noteController = TextEditingController();
    List<XFile> pickedImages = [];

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      shape:  RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: Theme.of(context).dividerColor, borderRadius: BorderRadius.circular(2)))),
               SizedBox(height: 16),
              Text(
                newStatus == 'selesai' ? 'Selesaikan Laporan' : 'Tanggapi Laporan',
                style:  TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
              ),
               SizedBox(height: 4),
              Text(
                'Status akan diubah ke "${newStatus == 'selesai' ? 'Selesai' : 'Diproses'}"',
                style: TextStyle(fontSize: 13, color: newStatus == 'selesai' ? AppColors.success : AppColors.secondary),
              ),
               SizedBox(height: 16),
              TextField(
                controller: noteController,
                maxLines: 3,
                style:  TextStyle(color: Theme.of(context).colorScheme.onSurface),
                decoration: InputDecoration(
                  labelText: newStatus == 'selesai' ? 'Catatan Penyelesaian' : 'Catatan Tindakan',
                  hintText: 'Jelaskan tindakan yang diambil...',
                  alignLabelWithHint: true,
                ),
              ),
               SizedBox(height: 12),
              // Optional photo attachment
              if (pickedImages.isNotEmpty) ...[
                SizedBox(
                  height: 64,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: pickedImages.length,
                    separatorBuilder: (_, _) =>  SizedBox(width: 8),
                    itemBuilder: (_, i) => Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: FutureBuilder<Uint8List>(
                            future: pickedImages[i].readAsBytes(),
                            builder: (_, snap) => snap.hasData
                                ? Image.memory(snap.data!, width: 64, height: 64, fit: BoxFit.cover)
                                : Container(width: 64, height: 64, color: Theme.of(context).colorScheme.surfaceContainerHighest),
                          ),
                        ),
                        Positioned(
                          top: 2, right: 2,
                          child: GestureDetector(
                            onTap: () => setSheetState(() => pickedImages.removeAt(i)),
                            child: Container(width: 18, height: 18, decoration:  BoxDecoration(color: Colors.black54, shape: BoxShape.circle), child:  Icon(Icons.close, size: 11, color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                 SizedBox(height: 12),
              ],
              GestureDetector(
                onTap: () async {
                  if (pickedImages.length >= 3) return;
                  final imgs = await showMultiImageSourcePicker(ctx, maxImages: 3 - pickedImages.length);
                  if (imgs.isNotEmpty) {
                    setSheetState(() => pickedImages.addAll(imgs.take(3 - pickedImages.length)));
                  }
                },
                child: Container(
                  padding:  EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(border: Border.all(color: Theme.of(context).dividerColor), borderRadius: BorderRadius.circular(8)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                     Icon(Icons.camera_alt_outlined, size: 18, color: AppColors.primary),
                     SizedBox(width: 6),
                    Text(
                      pickedImages.isEmpty ? 'Lampirkan Foto (opsional)' : '${pickedImages.length}/3 foto',
                      style:  TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w500),
                    ),
                  ]),
                ),
              ),
               SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (noteController.text.trim().isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar( SnackBar(content: Text('Tulis catatan'), behavior: SnackBarBehavior.floating));
                    return;
                  }
                  Navigator.of(ctx).pop(true);
                },
                style: FilledButton.styleFrom(backgroundColor: newStatus == 'selesai' ? AppColors.success : AppColors.primary),
                child: Text(newStatus == 'selesai' ? 'Selesaikan' : 'Kirim Tanggapan'),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final client = Supabase.instance.client;
        final userId = client.auth.currentUser!.id;

        // Upload response images if any
        List<String> imageUrls = [];
        for (final img in pickedImages) {
          final bytes = await img.readAsBytes();
          final ext = img.name.split('.').last;
          final path = 'reports/responses/$userId/${DateTime.now().millisecondsSinceEpoch}_${imageUrls.length}.$ext';
          await client.storage.from('post-images').uploadBinary(path, bytes, fileOptions:  FileOptions(upsert: true));
          imageUrls.add(client.storage.from('post-images').getPublicUrl(path));
        }

        final updates = <String, dynamic>{
          'status': newStatus,
          'response_note': noteController.text.trim(),
        };
        if (imageUrls.isNotEmpty) {
          updates['response_images'] = imageUrls;
        }
        if (newStatus == 'selesai') {
          updates['resolved_by'] = userId;
          updates['resolved_at'] = DateTime.now().toIso8601String();
        }
        await client.from('laporan_darurat').update(updates).eq('id', _report['id']);

        // Notify reporter
        try {
          final reporterId = _report['reporter_id'] as String;
          final responderProfile = await client.from('profiles').select('display_name').eq('id', userId).single();
          await NotificationHelper.notifyReportResponse(
            reportId: _report['id'] as String,
            reporterId: reporterId,
            newStatus: newStatus,
            responderName: responderProfile['display_name'] as String,
          );
        } catch (_) {}

        await _refreshReport();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
        }
      }
    }
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'kebakaran':
        return Icons.local_fire_department;
      case 'pencurian':
        return Icons.security;
      case 'banjir':
        return Icons.water;
      case 'kecelakaan':
        return Icons.car_crash;
      case 'mencurigakan':
        return Icons.visibility;
      default:
        return Icons.report;
    }
  }

  String _formatDateTime(DateTime dt) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}, ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

/// Timeline step widget for the report progress.
class _TimelineStep extends StatelessWidget {
  final bool isFirst;
  final bool isLast;
  final bool isActive;
  final Color color;
  final String title;
  final String subtitle;
  final String description;
  final List<String> images;

   _TimelineStep({
    required this.isFirst,
    required this.isLast,
    required this.isActive,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.description,
    this.images = const [],
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline line + dot
          SizedBox(
            width: 32,
            child: Column(
              children: [
                if (!isFirst)
                  Container(width: 2, height: 8, color: isActive ? color  : Theme.of(context).dividerColor),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isActive ? color  : Theme.of(context).dividerColor,
                  ),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 2, color: Theme.of(context).dividerColor)),
              ],
            ),
          ),
           SizedBox(width: 12),
          // Content
          Expanded(
            child: Padding(
              padding:  EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: isActive ? color : Theme.of(context).hintColor)),
                  if (subtitle.isNotEmpty)
                    Text(subtitle, style:  TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
                   SizedBox(height: 4),
                  Text(description, style: TextStyle(fontSize: 13, color: isActive ? Theme.of(context).colorScheme.onSurfaceVariant : Theme.of(context).hintColor)),
                  if (images.isNotEmpty) ...[
                     SizedBox(height: 8),
                    SizedBox(
                      height: 60,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: images.length,
                        separatorBuilder: (_, __) =>  SizedBox(width: 6),
                        itemBuilder: (_, i) => GestureDetector(
                          onTap: () => openImageViewer(
                            context,
                            images: images,
                            initialIndex: i,
                            heroPrefix: 'timeline-${title.toLowerCase()}',
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Hero(
                              tag: 'timeline-${title.toLowerCase()}-$i',
                              child: Image.network(images[i], width: 60, height: 60, fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(width: 60, height: 60, color: Theme.of(context).colorScheme.surfaceContainerHighest)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
