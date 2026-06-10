import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/features/pengumuman/data/models/announcement_model.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Modern page for editing an existing announcement (admin only).
class EditAnnouncementPage extends StatefulWidget {
  final AnnouncementModel announcement;

  const EditAnnouncementPage({super.key, required this.announcement});

  @override
  State<EditAnnouncementPage> createState() => _EditAnnouncementPageState();
}

class _EditAnnouncementPageState extends State<EditAnnouncementPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;
  late String _priority;
  bool _isSubmitting = false;

  late List<String> _existingImages;
  final List<XFile> _newImages = [];

  int get _totalImageCount => _existingImages.length + _newImages.length;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.announcement.title);
    _bodyController = TextEditingController(text: widget.announcement.body);
    _priority = widget.announcement.priority.toJson();
    _existingImages = widget.announcement.attachments
        .where((a) => a.type == 'image')
        .map((a) => a.url)
        .toList();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();

    if (title.isEmpty) {
      _showSnack('Judul wajib diisi');
      return;
    }
    if (body.isEmpty) {
      _showSnack('Isi pengumuman wajib diisi');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;

      List<Map<String, dynamic>> allAttachments = _existingImages
          .map((url) => {'url': url, 'filename': 'image', 'type': 'image'})
          .toList();

      for (final img in _newImages) {
        final bytes = await img.readAsBytes();
        final ext = img.name.split('.').last;
        final path = 'announcements/$userId/${DateTime.now().millisecondsSinceEpoch}_${allAttachments.length}.$ext';
        await client.storage.from('post-images').uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
        final url = client.storage.from('post-images').getPublicUrl(path);
        allAttachments.add({'url': url, 'filename': img.name, 'type': 'image'});
      }

      await client.from('pengumuman_announcements').update({
        'title': title,
        'body': body,
        'priority': _priority,
        'attachments': allAttachments,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', widget.announcement.id);

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _showSnack('Gagal: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
      backgroundColor: AppColors.surface,
      duration: const Duration(seconds: 2),
    ));
  }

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
          'Edit Pengumuman',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: 0.2),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  TextField(
                    controller: _titleController,
                    style: const TextStyle(fontSize: 16, color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                    decoration: _inputDecoration('Judul Pengumuman'),
                  ),
                  const SizedBox(height: 14),
                  // Body
                  TextField(
                    controller: _bodyController,
                    maxLines: 6,
                    style: const TextStyle(fontSize: 15, color: AppColors.textPrimary, height: 1.6),
                    decoration: _inputDecoration('Isi Pengumuman').copyWith(alignLabelWithHint: true),
                  ),
                  const SizedBox(height: 20),
                  // Priority
                  const Text('Prioritas', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _priorityChip('normal', 'Normal', AppColors.primary),
                      _priorityChip('important', 'Penting', AppColors.secondary),
                      _priorityChip('urgent', 'Darurat', AppColors.error),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // Photos
                  Row(
                    children: [
                      const Text('Foto', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      const SizedBox(width: 6),
                      Text('($_totalImageCount/3)', style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_totalImageCount > 0) ...[
                    SizedBox(
                      height: 88,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _totalImageCount,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          if (i < _existingImages.length) return _buildExistingImageTile(i);
                          return _buildNewImageTile(i - _existingImages.length);
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_totalImageCount < 3)
                    GestureDetector(
                      onTap: () async {
                        final remaining = 3 - _totalImageCount;
                        if (remaining <= 0) return;
                        final imgs = await showMultiImageSourcePicker(context, maxImages: remaining);
                        if (imgs.isNotEmpty) setState(() => _newImages.addAll(imgs.take(remaining)));
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.camera_alt_outlined, size: 20, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Text(
                              _totalImageCount == 0 ? 'Tambah Foto' : 'Tambah Foto Lagi',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.primary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          // Save bar
          Container(
            decoration: BoxDecoration(
              color: AppColors.background,
              border: Border(top: BorderSide(color: AppColors.surfaceVariant.withValues(alpha: 0.3))),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.35),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                        : const Text('Simpan Perubahan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.border)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  Widget _priorityChip(String value, String label, Color color) {
    final isSelected = _priority == value;
    return GestureDetector(
      onTap: () => setState(() => _priority = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        constraints: const BoxConstraints(minHeight: 44),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.12) : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? color : AppColors.border, width: isSelected ? 1.5 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? color : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExistingImageTile(int index) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            _existingImages[index],
            width: 88,
            height: 88,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              width: 88,
              height: 88,
              color: AppColors.surfaceVariant,
              child: const Icon(Icons.image_outlined, color: AppColors.textTertiary),
            ),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: () => setState(() => _existingImages.removeAt(index)),
            child: Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 12, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNewImageTile(int index) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: FutureBuilder<Uint8List>(
            future: _newImages[index].readAsBytes(),
            builder: (_, snap) => snap.hasData
                ? Image.memory(snap.data!, width: 88, height: 88, fit: BoxFit.cover)
                : Container(width: 88, height: 88, color: AppColors.surfaceVariant),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: () => setState(() => _newImages.removeAt(index)),
            child: Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 12, color: Colors.white),
            ),
          ),
        ),
        Positioned(
          bottom: 4,
          left: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(4)),
            child: const Text('BARU', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ),
      ],
    );
  }
}
