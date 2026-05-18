import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/features/pengumuman/data/models/announcement_model.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Page for editing an existing announcement (admin/super_admin only).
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

  // Photo management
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Judul wajib diisi'), behavior: SnackBarBehavior.floating));
      return;
    }
    if (body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Isi pengumuman wajib diisi'), behavior: SnackBarBehavior.floating));
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;

      // Upload new images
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
      appBar: AppBar(title: const Text('Edit Pengumuman')),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _titleController,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Judul Pengumuman'),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _bodyController,
                    maxLines: 6,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Isi Pengumuman', alignLabelWithHint: true),
                  ),
                  const SizedBox(height: 20),
                  const Text('Prioritas', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      _priorityChip('normal', 'Normal', AppColors.primary),
                      _priorityChip('important', 'Penting', AppColors.secondary),
                      _priorityChip('urgent', 'Darurat', AppColors.error),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // Photos section
                  const Text('Foto', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  if (_totalImageCount > 0) ...[
                    SizedBox(
                      height: 88,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _totalImageCount,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          if (i < _existingImages.length) {
                            return _buildExistingImageTile(i);
                          } else {
                            return _buildNewImageTile(i - _existingImages.length);
                          }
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
                        if (imgs.isNotEmpty) {
                          setState(() => _newImages.addAll(imgs.take(remaining)));
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.camera_alt_outlined, size: 20, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Text(
                            _totalImageCount == 0 ? 'Tambah Foto' : 'Tambah Foto ($_totalImageCount/3)',
                            style: const TextStyle(fontSize: 14, color: AppColors.primary, fontWeight: FontWeight.w500),
                          ),
                        ]),
                      ),
                    ),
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
                child: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Simpan Perubahan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExistingImageTile(int index) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            _existingImages[index],
            width: 88, height: 88, fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(width: 88, height: 88, color: AppColors.surfaceVariant, child: const Icon(Icons.image_outlined, color: AppColors.textTertiary)),
          ),
        ),
        Positioned(
          top: 4, right: 4,
          child: GestureDetector(
            onTap: () => setState(() => _existingImages.removeAt(index)),
            child: Container(width: 22, height: 22, decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle), child: const Icon(Icons.close, size: 13, color: Colors.white)),
          ),
        ),
      ],
    );
  }

  Widget _buildNewImageTile(int index) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: FutureBuilder<Uint8List>(
            future: _newImages[index].readAsBytes(),
            builder: (_, snap) => snap.hasData
                ? Image.memory(snap.data!, width: 88, height: 88, fit: BoxFit.cover)
                : Container(width: 88, height: 88, color: AppColors.surfaceVariant),
          ),
        ),
        Positioned(
          top: 4, right: 4,
          child: GestureDetector(
            onTap: () => setState(() => _newImages.removeAt(index)),
            child: Container(width: 22, height: 22, decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle), child: const Icon(Icons.close, size: 13, color: Colors.white)),
          ),
        ),
        Positioned(
          bottom: 4, left: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(4)),
            child: const Text('BARU', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ),
      ],
    );
  }

  Widget _priorityChip(String value, String label, Color color) {
    final isSelected = _priority == value;
    return GestureDetector(
      onTap: () => setState(() => _priority = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: const BoxConstraints(minHeight: 44),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isSelected ? color : AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 13, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400, color: isSelected ? color : AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}
