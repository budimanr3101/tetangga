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
  const LaporanDaruratPage({super.key, this.isAdmin = false});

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
      MaterialPageRoute(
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(title: const Text('Laporan Darurat')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
          : _reports.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shield_outlined, size: 48, color: AppColors.textTertiary),
                      SizedBox(height: 8),
                      Text('Tidak ada laporan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                      SizedBox(height: 4),
                      Text('Lingkungan aman!', style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadReports,
                  color: AppColors.primary,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _reports.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _buildReportCard(_reports[i]),
                  ),
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => const _CreateReportPage()),
          );
          if (result == true) _loadReports();
        },
        backgroundColor: AppColors.error,
        icon: const Icon(Icons.warning_amber, color: Colors.white),
        label: const Text('Lapor!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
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
          MaterialPageRoute(builder: (_) => LaporanDetailPage(
            report: report,
            isAdmin: widget.isAdmin,
            onRespond: widget.isAdmin ? (r) => _showResponseForm(r) : null,
          )),
        );
        _loadReports();
      },
      child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: status == 'selesai' ? AppColors.success.withValues(alpha: 0.04) : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: status == 'selesai'
              ? AppColors.success.withValues(alpha: 0.4)
              : status == 'dilaporkan'
                  ? AppColors.error.withValues(alpha: 0.5)
                  : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(categoryIcons[category] ?? Icons.report, size: 20, color: AppColors.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  category.toUpperCase(),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.error, letterSpacing: 0.5),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(statusLabel, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: statusColor)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(description, style: const TextStyle(fontSize: 14, color: AppColors.textPrimary, height: 1.4), maxLines: 3, overflow: TextOverflow.ellipsis),
          // Report images
          if (images.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 80,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: images.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => openImageViewer(
                    context,
                    images: images,
                    initialIndex: i,
                    heroPrefix: 'list-${report['id']}',
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(images[i], width: 80, height: 80, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(width: 80, height: 80, color: AppColors.surfaceVariant, child: const Icon(Icons.image_outlined, color: AppColors.textTertiary, size: 20))),
                  ),
                ),
              ),
            ),
          ],
          // Response from security/admin
          if (responseNote != null && responseNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Tanggapan:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primary)),
                  const SizedBox(height: 4),
                  Text(responseNote, style: const TextStyle(fontSize: 12, color: AppColors.textPrimary)),
                  if (responseImages.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 60,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: responseImages.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 4),
                        itemBuilder: (_, i) => GestureDetector(
                          onTap: () => openImageViewer(
                            context,
                            images: responseImages,
                            initialIndex: i,
                            heroPrefix: 'list-response-${report['id']}',
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.network(responseImages[i], width: 60, height: 60, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(width: 60, height: 60, color: AppColors.surfaceVariant)),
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
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 14, color: AppColors.textTertiary),
                const SizedBox(width: 4),
                Text(location, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Text('$reporterName · ${_formatTime(createdAt)}', style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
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
  const _CreateReportPage();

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
    ('kebakaran', Icons.local_fire_department, 'Kebakaran'),
    ('pencurian', Icons.security, 'Pencurian'),
    ('banjir', Icons.water, 'Banjir'),
    ('kecelakaan', Icons.car_crash, 'Kecelakaan'),
    ('mencurigakan', Icons.visibility, 'Mencurigakan'),
    ('lainnya', Icons.report, 'Lainnya'),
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Jelaskan kejadian'), behavior: SnackBarBehavior.floating));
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
        await client.storage.from('post-images').uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(title: const Text('Buat Laporan')),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Jenis Kejadian', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categories.map((c) {
                      final isSelected = _category == c.$1;
                      return GestureDetector(
                        onTap: () => setState(() => _category = c.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.error.withValues(alpha: 0.12) : AppColors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: isSelected ? AppColors.error : AppColors.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(c.$2, size: 16, color: isSelected ? AppColors.error : AppColors.textSecondary),
                              const SizedBox(width: 6),
                              Text(c.$3, style: TextStyle(fontSize: 13, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400, color: isSelected ? AppColors.error : AppColors.textPrimary)),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _descController,
                    maxLines: 4,
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
                    decoration: const InputDecoration(labelText: 'Jelaskan kejadian', hintText: 'Apa yang terjadi?', alignLabelWithHint: true),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _locationController,
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
                    decoration: const InputDecoration(labelText: 'Lokasi', hintText: 'Depan rumah Blok A No. 5', prefixIcon: Icon(Icons.location_on_outlined, size: 20)),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: () async {
                      if (_images.length >= 3) return;
                      final imgs = await showMultiImageSourcePicker(context, maxImages: 3 - _images.length);
                      setState(() => _images.addAll(imgs.take(3 - _images.length)));
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.camera_alt_outlined, size: 20, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Text(_images.isEmpty ? 'Tambah Foto Bukti' : '${_images.length}/3 foto', style: const TextStyle(fontSize: 14, color: AppColors.primary, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                  ),
                  if (_images.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 80,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _images.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) => Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: FutureBuilder<Uint8List>(
                                future: _images[i].readAsBytes(),
                                builder: (_, snap) => snap.hasData
                                    ? Image.memory(snap.data!, width: 80, height: 80, fit: BoxFit.cover)
                                    : Container(width: 80, height: 80, color: AppColors.surfaceVariant),
                              ),
                            ),
                            Positioned(top: 2, right: 2, child: GestureDetector(
                              onTap: () => setState(() => _images.removeAt(i)),
                              child: Container(width: 20, height: 20, decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle), child: const Icon(Icons.close, size: 12, color: Colors.white)),
                            )),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                child: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Kirim Laporan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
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

  const _ResponseFormPage({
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tulis catatan tanggapan'), behavior: SnackBarBehavior.floating));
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
        await client.storage.from('post-images').uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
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

  @override
  Widget build(BuildContext context) {
    final isResolving = widget.newStatus == 'selesai';

    return Scaffold(
      appBar: AppBar(
        title: Text(isResolving ? 'Selesaikan Laporan' : 'Tanggapi Laporan'),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status info
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (isResolving ? AppColors.success : AppColors.secondary).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: (isResolving ? AppColors.success : AppColors.secondary).withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        Icon(isResolving ? Icons.check_circle_outline : Icons.timelapse, size: 20, color: isResolving ? AppColors.success : AppColors.secondary),
                        const SizedBox(width: 8),
                        Text(
                          isResolving ? 'Status akan diubah ke "Selesai"' : 'Status akan diubah ke "Diproses"',
                          style: TextStyle(fontSize: 13, color: isResolving ? AppColors.success : AppColors.secondary, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Note
                  TextField(
                    controller: _noteController,
                    maxLines: 4,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      labelText: isResolving ? 'Catatan Penyelesaian' : 'Catatan Tindakan',
                      hintText: isResolving ? 'Jelaskan apa yang sudah dilakukan...' : 'Jelaskan tindakan yang diambil...',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Photo proof
                  const Text('Foto Bukti Tindakan', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () async {
                      if (_images.length >= 3) return;
                      final imgs = await showMultiImageSourcePicker(context, maxImages: 3 - _images.length);
                      if (imgs.isNotEmpty) setState(() => _images.addAll(imgs.take(3 - _images.length)));
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.camera_alt_outlined, size: 20, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text(_images.isEmpty ? 'Upload Foto Bukti' : '${_images.length}/3 foto', style: const TextStyle(fontSize: 14, color: AppColors.primary, fontWeight: FontWeight.w500)),
                      ]),
                    ),
                  ),
                  if (_images.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 80,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _images.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) => Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: FutureBuilder<Uint8List>(
                                future: _images[i].readAsBytes(),
                                builder: (_, snap) => snap.hasData
                                    ? Image.memory(snap.data!, width: 80, height: 80, fit: BoxFit.cover)
                                    : Container(width: 80, height: 80, color: AppColors.surfaceVariant),
                              ),
                            ),
                            Positioned(top: 2, right: 2, child: GestureDetector(
                              onTap: () => setState(() => _images.removeAt(i)),
                              child: Container(width: 20, height: 20, decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle), child: const Icon(Icons.close, size: 12, color: Colors.white)),
                            )),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  const Text('Foto hasil tindakan untuk update ke pelapor', style: TextStyle(fontSize: 11, color: AppColors.textTertiary)),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: isResolving ? AppColors.success : AppColors.primary,
                ),
                child: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(isResolving ? 'Selesaikan Laporan' : 'Kirim Tanggapan', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
