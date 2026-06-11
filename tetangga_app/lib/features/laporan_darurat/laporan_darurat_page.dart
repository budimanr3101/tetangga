import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/notifications/notification_helper.dart';
import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/features/laporan_darurat/laporan_detail_page.dart';
import 'package:tetangga_app/features/papan_warga/ui/image_viewer_page.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Emergency Reports page — view all reports + create new ones.
class LaporanDaruratPage extends StatefulWidget {
  final bool isAdmin;
   LaporanDaruratPage({super.key, this.isAdmin = false});

  @override
  State<LaporanDaruratPage> createState() => _LaporanDaruratPageState();
}

class _LaporanDaruratPageState extends State<LaporanDaruratPage> {
  List<Map<String, dynamic>> _reports = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    try {
      final response = await Supabase.instance.client
          .from('laporan_darurat')
          .select('*, profiles!reporter_id(display_name, unit_label)')
          .order('created_at', ascending: false)
          .limit(50);
      if (mounted) {
        setState(() {
          _reports = List<Map<String, dynamic>>.from(response);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateStatus(String reportId, String newStatus, {String? note, List<String>? images}) async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final updates = <String, dynamic>{
        'status': newStatus,
        'resolved_by': newStatus == 'selesai' ? userId : null,
        'resolved_at': newStatus == 'selesai' ? DateTime.now().toIso8601String() : null,
      };
      if (note != null && note.isNotEmpty) updates['response_note'] = note;
      if (images != null && images.isNotEmpty) updates['response_images'] = images;

      await client.from('laporan_darurat').update(updates).eq('id', reportId);

      // Notify the reporter about the response
      try {
        final report = await client.from('laporan_darurat').select('reporter_id').eq('id', reportId).single();
        final responderProfile = await client.from('profiles').select('display_name').eq('id', userId).single();
        await NotificationHelper.notifyReportResponse(
          reportId: reportId,
          reporterId: report['reporter_id'] as String,
          newStatus: newStatus,
          responderName: responderProfile['display_name'] as String,
        );
      } catch (_) {}

      await _loadReports();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
      }
    }
  }

  void _showResponseForm(Map<String, dynamic> report) {
    final reportId = report['id'] as String;
    final currentStatus = report['status'] as String;
    final newStatus = currentStatus == 'dilaporkan' ? 'diproses' : 'selesai';

    Navigator.of(context).push(
      _buildRoute(
        builder: (_) => _ResponseFormPage(
          reportId: reportId,
          newStatus: newStatus,
          onSubmit: (note, images) async {
            await _updateStatus(reportId, newStatus, note: note, images: images);
          },
        ),
      ),
    );
  }

  Route<T> _buildRoute<T>({required WidgetBuilder builder}) {
    return PageRouteBuilder<T>(
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final begin = Offset(1.0, 0.0);
        final end = Offset.zero;
        final curve = Curves.easeInOutCubic;
        final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
        final offsetAnimation = animation.drive(tween);
        return SlideTransition(position: offsetAnimation, child: child);
      },
    );
  }

  Widget _stagger(int index, Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 350 + (index * 60)),
      curve: Curves.easeOutCubic,
      builder: (context, value, childWidget) {
        return Transform.translate(
          offset: Offset(0, 12 * (1 - value)),
          child: Opacity(opacity: value, child: childWidget),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title:  Text(
          'Laporan Darurat',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        leading: IconButton(
          icon: Container(
            padding:  EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child:  Icon(Icons.arrow_back_ios_new, size: 16),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _isLoading
          ?  Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
          : _reports.isEmpty
              ? Center(
                  child: _stagger(0, Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child:  Icon(Icons.shield_outlined, size: 36, color: AppColors.success),
                      ),
                       SizedBox(height: 16),
                       Text('Tidak ada laporan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface)),
                       SizedBox(height: 4),
                       Text('Lingkungan aman!', style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ],
                  )),
                )
              : RefreshIndicator(
                  onRefresh: _loadReports,
                  color: AppColors.primary,
                  child: ListView.separated(
                    padding:  EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    itemCount: _reports.length,
                    separatorBuilder: (_, __) =>  SizedBox(height: 10),
                    itemBuilder: (_, i) => _stagger(i, _buildReportCard(_reports[i])),
                  ),
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.of(context).push<bool>(
            _buildRoute(builder: (_) =>  _CreateReportPage()),
          );
          if (result == true) _loadReports();
        },
        backgroundColor: AppColors.error,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon:  Icon(Icons.warning_amber, color: Colors.white),
        label:  Text('Lapor!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
      ),
    );
  }

  Widget _buildReportCard(Map<String, dynamic> report) {
    final category = report['category'] as String;
    final description = report['description'] as String;
    final status = report['status'] as String;
    final createdAt = DateTime.parse(report['created_at'] as String);
    final profile = report['profiles'] as Map<String, dynamic>?;
    final reporterName = profile?['display_name'] as String? ?? 'Anonim';
    final location = report['location_text'] as String? ?? '';
    final images = List<String>.from(report['images'] ?? []);
    final responseNote = report['response_note'] as String?;
    final responseImages = List<String>.from(report['response_images'] ?? []);

    final Color statusColor;
    final String statusLabel;
    switch (status) {
      case 'diproses':
        statusColor = AppColors.secondary;
        statusLabel = 'Diproses';
        break;
      case 'selesai':
        statusColor = AppColors.success;
        statusLabel = 'Selesai';
        break;
      default:
        statusColor = AppColors.error;
        statusLabel = 'Dilaporkan';
    }

    final categoryIcons = {
      'kebakaran': Icons.local_fire_department,
      'pencurian': Icons.security,
      'banjir': Icons.water,
      'kecelakaan': Icons.car_crash,
      'mencurigakan': Icons.visibility,
      'lainnya': Icons.report,
    };

    return GestureDetector(
      onTap: () async {
        await Navigator.of(context).push(
          _buildRoute(
            builder: (_) => LaporanDetailPage(
              report: report,
              isAdmin: widget.isAdmin,
              onRespond: widget.isAdmin ? (r) => _showResponseForm(r) : null,
            ),
          ),
        );
        _loadReports();
      },
      child: Container(
        padding:  EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: status == 'selesai' ? AppColors.success.withValues(alpha: 0.04)  : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: status == 'selesai'
                ? AppColors.success.withValues(alpha: 0.3)
                : status == 'dilaporkan'
                    ? AppColors.error.withValues(alpha: 0.4)
                     : Theme.of(context).dividerColor,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(categoryIcons[category] ?? Icons.report, size: 18, color: AppColors.error),
                ),
                 SizedBox(width: 10),
                Expanded(
                  child: Text(
                    category.toUpperCase(),
                    style:  TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.error, letterSpacing: 0.5),
                  ),
                ),
                Container(
                  padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: statusColor.withValues(alpha: 0.2)),
                  ),
                  child: Text(statusLabel, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: statusColor, letterSpacing: 0.3)),
                ),
              ],
            ),
             SizedBox(height: 12),
            Text(description, style:  TextStyle(fontSize: 15, color: Theme.of(context).colorScheme.onSurface, height: 1.4, fontWeight: FontWeight.w500), maxLines: 3, overflow: TextOverflow.ellipsis),
            // Report images
            if (images.isNotEmpty) ...[
               SizedBox(height: 12),
              SizedBox(
                height: 80,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: images.length,
                  separatorBuilder: (_, __) =>  SizedBox(width: 8),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => openImageViewer(
                      context,
                      images: images,
                      initialIndex: i,
                      heroPrefix: 'list-${report['id']}',
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(images[i], width: 80, height: 80, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(width: 80, height: 80, color: Theme.of(context).colorScheme.surfaceContainerHighest, child:  Icon(Icons.image_outlined, color: Theme.of(context).hintColor, size: 20))),
                    ),
                  ),
                ),
              ),
            ],
            // Response from security/admin
            if (responseNote != null && responseNote.isNotEmpty) ...[
               SizedBox(height: 12),
              Container(
                padding:  EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.15)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                     Text('Tanggapan:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary)),
                     SizedBox(height: 4),
                    Text(responseNote, style:  TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface)),
                    if (responseImages.isNotEmpty) ...[
                       SizedBox(height: 8),
                      SizedBox(
                        height: 60,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: responseImages.length,
                          separatorBuilder: (_, __) =>  SizedBox(width: 6),
                          itemBuilder: (_, i) => GestureDetector(
                            onTap: () => openImageViewer(
                              context,
                              images: responseImages,
                              initialIndex: i,
                              heroPrefix: 'list-response-${report['id']}',
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(responseImages[i], width: 60, height: 60, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(width: 60, height: 60, color: Theme.of(context).colorScheme.surfaceContainerHighest)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (location.isNotEmpty) ...[
               SizedBox(height: 8),
              Row(
                children: [
                   Icon(Icons.location_on_outlined, size: 14, color: Theme.of(context).hintColor),
                   SizedBox(width: 4),
                  Text(location, style:  TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ],
              ),
            ],
             SizedBox(height: 10),
            Row(
              children: [
                Text('$reporterName · ${_formatTime(createdAt)}', style:  TextStyle(fontSize: 11, color: Theme.of(context).hintColor, fontWeight: FontWeight.w500)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    return '${diff.inDays} hari lalu';
  }
}

/// Create emergency report page.
class _CreateReportPage extends StatefulWidget {
   _CreateReportPage();

  @override
  State<_CreateReportPage> createState() => _CreateReportPageState();
}

class _CreateReportPageState extends State<_CreateReportPage> {
  final _descController = TextEditingController();
  final _locationController = TextEditingController();
  String _category = 'mencurigakan';
  final List<XFile> _images = [];
  bool _isSubmitting = false;

  final _categories = [
    ('kebakaran', Icons.local_fire_department, 'Kebakaran', AppColors.error),
    ('pencurian', Icons.security, 'Pencurian', AppColors.warning),
    ('banjir', Icons.water, 'Banjir', AppColors.info),
    ('kecelakaan', Icons.car_crash, 'Kecelakaan', AppColors.secondary),
    ('mencurigakan', Icons.visibility, 'Mencurigakan', AppColors.primary),
    ('lainnya', Icons.report, 'Lainnya', AppColors.textTertiary),
  ];

  @override
  void initState() {
    super.initState();
    _setDefaultLocation();
  }

  Future<void> _setDefaultLocation() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) return;
      final profile = await client.from('profiles').select('unit_label').eq('id', userId).single();
      final unitLabel = profile['unit_label'] as String? ?? '';
      if (unitLabel.isNotEmpty && mounted) {
        _locationController.text = 'Dekat $unitLabel';
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _descController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_descController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar( SnackBar(content: Text('Jelaskan kejadian'), behavior: SnackBarBehavior.floating));
      return;
    }
    setState(() => _isSubmitting = true);

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();

      // Upload images
      List<String> imageUrls = [];
      for (final img in _images) {
        final bytes = await img.readAsBytes();
        final ext = img.name.split('.').last;
        final path = 'reports/$userId/${DateTime.now().millisecondsSinceEpoch}_${imageUrls.length}.$ext';
        await client.storage.from('post-images').uploadBinary(path, bytes, fileOptions:  FileOptions(upsert: true));
        imageUrls.add(client.storage.from('post-images').getPublicUrl(path));
      }

      final insertResponse = await client.from('laporan_darurat').insert({
        'tenant_id': profile['tenant_id'],
        'reporter_id': userId,
        'category': _category,
        'description': _descController.text.trim(),
        'images': imageUrls,
        'location_text': _locationController.text.trim().isNotEmpty ? _locationController.text.trim() : null,
      }).select('id').single();

      final reportId = insertResponse['id'] as String;

      // Notify admins and security about the report
      try {
        final displayName = (await client.from('profiles').select('display_name').eq('id', userId).single())['display_name'] as String;
        await NotificationHelper.notifyEmergencyReport(
          tenantId: profile['tenant_id'] as String,
          reporterName: displayName,
          category: _category,
          reportId: reportId,
        );
      } catch (_) {}

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required Color iconColor,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style:  TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 15, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        contentPadding:  EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelText: label,
        labelStyle:  TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
        hintText: hint,
        hintStyle: TextStyle(color: Theme.of(context).hintColor.withValues(alpha: 0.5)),
        prefixIcon: Padding(
          padding:  EdgeInsets.symmetric(horizontal: 16),
          child: Icon(icon, size: 22, color: iconColor),
        ),
        prefixIconConstraints:  BoxConstraints(minWidth: 48, minHeight: 48),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:  BorderSide(color: Theme.of(context).dividerColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:  BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title:  Text('Buat Laporan', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        leading: IconButton(
          icon: Container(
            padding:  EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child:  Icon(Icons.arrow_back_ios_new, size: 16),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding:  EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                   Text('Jenis Kejadian', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                   SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categories.map((c) {
                      final isSelected = _category == c.$1;
                      return GestureDetector(
                        onTap: () => setState(() => _category = c.$1),
                        child: Container(
                          padding:  EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected ? c.$4.withValues(alpha: 0.12)  : Theme.of(context).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isSelected ? c.$4  : Theme.of(context).dividerColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(c.$2, size: 16, color: isSelected ? c.$4 : Theme.of(context).colorScheme.onSurfaceVariant),
                               SizedBox(width: 6),
                              Text(c.$3, style: TextStyle(fontSize: 13, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500, color: isSelected ? c.$4 : Theme.of(context).colorScheme.onSurface)),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                   SizedBox(height: 24),
                  _field(
                    controller: _descController,
                    label: 'Jelaskan Kejadian',
                    hint: 'Apa yang terjadi?',
                    icon: Icons.description_outlined,
                    iconColor: AppColors.warning,
                    maxLines: 4,
                  ),
                   SizedBox(height: 14),
                  _field(
                    controller: _locationController,
                    label: 'Lokasi',
                    hint: 'Depan rumah Blok A No. 5',
                    icon: Icons.location_on_outlined,
                    iconColor: AppColors.info,
                  ),
                   SizedBox(height: 20),
                  GestureDetector(
                    onTap: () async {
                      if (_images.length >= 3) return;
                      final imgs = await showMultiImageSourcePicker(context, maxImages: 3 - _images.length);
                      setState(() => _images.addAll(imgs.take(3 - _images.length)));
                    },
                    child: Container(
                      padding:  EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        border: Border.all(color: Theme.of(context).dividerColor),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.camera_alt_outlined, size: 20, color: _images.isEmpty ? AppColors.primary : Theme.of(context).colorScheme.onSurfaceVariant),
                           SizedBox(width: 8),
                          Text(
                            _images.isEmpty ? 'Tambah Foto Bukti' : '${_images.length}/3 foto',
                            style: TextStyle(fontSize: 14, color: _images.isEmpty ? AppColors.primary : Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_images.isNotEmpty) ...[
                     SizedBox(height: 14),
                    SizedBox(
                      height: 80,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _images.length,
                        separatorBuilder: (_, __) =>  SizedBox(width: 8),
                        itemBuilder: (_, i) => Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: FutureBuilder<Uint8List>(
                                future: _images[i].readAsBytes(),
                                builder: (_, snap) => snap.hasData
                                    ? Image.memory(snap.data!, width: 80, height: 80, fit: BoxFit.cover)
                                    : Container(width: 80, height: 80, color: Theme.of(context).colorScheme.surfaceContainerHighest),
                              ),
                            ),
                            Positioned(top: 4, right: 4, child: GestureDetector(
                              onTap: () => setState(() => _images.removeAt(i)),
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                                child:  Icon(Icons.close, size: 12, color: Colors.white),
                              ),
                            )),
                          ],
                        ),
                      ),
                    ),
                  ],
                   SizedBox(height: 24),
                ],
              ),
            ),
          ),
          Padding(
            padding:  EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: GestureDetector(
                onTap: _isSubmitting ? null : _submit,
                child: Container(
                  decoration: BoxDecoration(
                    color: _isSubmitting ? AppColors.error.withValues(alpha: 0.5) : AppColors.error,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: _isSubmitting
                      ?  SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      :  Text('Kirim Laporan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Response form for security/admin to respond to a report.
class _ResponseFormPage extends StatefulWidget {
  final String reportId;
  final String newStatus;
  final Future<void> Function(String note, List<String> images) onSubmit;

   _ResponseFormPage({
    required this.reportId,
    required this.newStatus,
    required this.onSubmit,
  });

  @override
  State<_ResponseFormPage> createState() => _ResponseFormPageState();
}

class _ResponseFormPageState extends State<_ResponseFormPage> {
  final _noteController = TextEditingController();
  final List<XFile> _images = [];
  bool _isSubmitting = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_noteController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar( SnackBar(content: Text('Tulis catatan tanggapan'), behavior: SnackBarBehavior.floating));
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Upload images
      List<String> imageUrls = [];
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;

      for (final img in _images) {
        final bytes = await img.readAsBytes();
        final ext = img.name.split('.').last;
        final path = 'reports/responses/$userId/${DateTime.now().millisecondsSinceEpoch}_${imageUrls.length}.$ext';
        await client.storage.from('post-images').uploadBinary(path, bytes, fileOptions:  FileOptions(upsert: true));
        imageUrls.add(client.storage.from('post-images').getPublicUrl(path));
      }

      await widget.onSubmit(_noteController.text.trim(), imageUrls);

      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required Color iconColor,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style:  TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 15, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        contentPadding:  EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelText: label,
        labelStyle:  TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
        hintText: hint,
        hintStyle: TextStyle(color: Theme.of(context).hintColor.withValues(alpha: 0.5)),
        prefixIcon: Padding(
          padding:  EdgeInsets.symmetric(horizontal: 16),
          child: Icon(icon, size: 22, color: iconColor),
        ),
        prefixIconConstraints:  BoxConstraints(minWidth: 48, minHeight: 48),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:  BorderSide(color: Theme.of(context).dividerColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:  BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isResolving = widget.newStatus == 'selesai';
    final accentColor = isResolving ? AppColors.success : AppColors.primary;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          isResolving ? 'Selesaikan Laporan' : 'Tanggapi Laporan',
          style:  TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        leading: IconButton(
          icon: Container(
            padding:  EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child:  Icon(Icons.arrow_back_ios_new, size: 16),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding:  EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status info
                  Container(
                    padding:  EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accentColor.withValues(alpha: 0.12),
                          accentColor.withValues(alpha: 0.04),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: accentColor.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            isResolving ? Icons.check_circle_outline : Icons.timelapse,
                            size: 20,
                            color: accentColor,
                          ),
                        ),
                         SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            isResolving ? 'Status akan diubah ke "Selesai"' : 'Status akan diubah ke "Diproses"',
                            style: TextStyle(fontSize: 14, color: accentColor, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                   SizedBox(height: 20),
                  // Note
                  _field(
                    controller: _noteController,
                    label: isResolving ? 'Catatan Penyelesaian' : 'Catatan Tindakan',
                    hint: isResolving ? 'Jelaskan apa yang sudah dilakukan...' : 'Jelaskan tindakan yang diambil...',
                    icon: Icons.edit_note,
                    iconColor: accentColor,
                    maxLines: 4,
                  ),
                   SizedBox(height: 20),
                  // Photo proof
                  Row(
                    children: [
                      Container(
                        width: 3,
                        height: 14,
                        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(2)),
                      ),
                       SizedBox(width: 8),
                       Text('Foto Bukti Tindakan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ],
                  ),
                   SizedBox(height: 10),
                  GestureDetector(
                    onTap: () async {
                      if (_images.length >= 3) return;
                      final imgs = await showMultiImageSourcePicker(context, maxImages: 3 - _images.length);
                      if (imgs.isNotEmpty) setState(() => _images.addAll(imgs.take(3 - _images.length)));
                    },
                    child: Container(
                      padding:  EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        border: Border.all(color: Theme.of(context).dividerColor),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.camera_alt_outlined, size: 20, color: _images.isEmpty ? AppColors.primary : Theme.of(context).colorScheme.onSurfaceVariant),
                           SizedBox(width: 8),
                          Text(
                            _images.isEmpty ? 'Upload Foto Bukti' : '${_images.length}/3 foto',
                            style: TextStyle(fontSize: 14, color: _images.isEmpty ? AppColors.primary : Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_images.isNotEmpty) ...[
                     SizedBox(height: 14),
                    SizedBox(
                      height: 80,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _images.length,
                        separatorBuilder: (_, __) =>  SizedBox(width: 8),
                        itemBuilder: (_, i) => Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: FutureBuilder<Uint8List>(
                                future: _images[i].readAsBytes(),
                                builder: (_, snap) => snap.hasData
                                    ? Image.memory(snap.data!, width: 80, height: 80, fit: BoxFit.cover)
                                    : Container(width: 80, height: 80, color: Theme.of(context).colorScheme.surfaceContainerHighest),
                              ),
                            ),
                            Positioned(top: 4, right: 4, child: GestureDetector(
                              onTap: () => setState(() => _images.removeAt(i)),
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                                child:  Icon(Icons.close, size: 12, color: Colors.white),
                              ),
                            )),
                          ],
                        ),
                      ),
                    ),
                  ],
                   SizedBox(height: 8),
                   Text('Foto hasil tindakan untuk update ke pelapor', style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                   SizedBox(height: 24),
                ],
              ),
            ),
          ),
          Padding(
            padding:  EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: GestureDetector(
                onTap: _isSubmitting ? null : _submit,
                child: Container(
                  decoration: BoxDecoration(
                    color: _isSubmitting ? accentColor.withValues(alpha: 0.5) : accentColor,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: _isSubmitting
                      ?  SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(
                          isResolving ? 'Selesaikan Laporan' : 'Kirim Tanggapan',
                          style:  TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
