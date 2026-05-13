import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Page for creating a new announcement (admin/super_admin only).
/// Form-based layout matching marketplace style.
class CreateAnnouncementPage extends StatefulWidget {
  const CreateAnnouncementPage({super.key});

  @override
  State<CreateAnnouncementPage> createState() => _CreateAnnouncementPageState();
}

class _CreateAnnouncementPageState extends State<CreateAnnouncementPage> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _imagePicker = ImagePicker();
  String _priority = 'normal';
  bool _isPinned = false;
  bool _isSubmitting = false;
  final List<XFile> _selectedImages = [];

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
      final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();

      // Upload images
      List<Map<String, dynamic>> attachments = [];
      for (final image in _selectedImages) {
        try {
          final bytes = await image.readAsBytes();
          final ext = image.name.split('.').last;
          final path = 'announcements/$userId/${DateTime.now().millisecondsSinceEpoch}_${attachments.length}.$ext';
          await client.storage.from('post-images').uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
          final url = client.storage.from('post-images').getPublicUrl(path);
          attachments.add({'url': url, 'filename': image.name, 'type': 'image'});
        } catch (_) {}
      }

      await client.from('pengumuman_announcements').insert({
        'tenant_id': profile['tenant_id'],
        'author_id': userId,
        'title': title,
        'body': body,
        'priority': _priority,
        'is_pinned': _isPinned,
        'attachments': attachments,
      });

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), backgroundColor: AppColors.error, behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Buat Pengumuman')),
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
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Judul Pengumuman', hintText: 'Pemadaman listrik besok'),
                  ),
                  const SizedBox(height: 12),
                  // Body
                  TextField(
                    controller: _bodyController,
                    maxLines: 5,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Isi Pengumuman', hintText: 'Tulis detail pengumuman...', alignLabelWithHint: true),
                  ),
                  const SizedBox(height: 16),
                  // Priority
                  const Text('Prioritas', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      _priorityChip('normal', 'Normal', AppColors.primary),
                      _priorityChip('important', 'Penting', AppColors.secondary),
                      _priorityChip('urgent', 'Darurat', AppColors.error),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Pin toggle
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Icon(_isPinned ? Icons.push_pin : Icons.push_pin_outlined, size: 18, color: _isPinned ? AppColors.primary : AppColors.textSecondary),
                        const SizedBox(width: 8),
                        const Expanded(child: Text('Sematkan di Beranda', style: TextStyle(fontSize: 14, color: AppColors.textPrimary))),
                        Switch(value: _isPinned, onChanged: (v) => setState(() => _isPinned = v), activeTrackColor: AppColors.primary),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Photo
                  GestureDetector(
                    onTap: () async {
                      if (_selectedImages.length >= 3) return;
                      final imgs = await showMultiImageSourcePicker(context, maxImages: 3 - _selectedImages.length);
                      if (imgs.isNotEmpty) setState(() => _selectedImages.addAll(imgs.take(3 - _selectedImages.length)));
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.camera_alt_outlined, size: 20, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text(_selectedImages.isEmpty ? 'Tambah Foto' : '${_selectedImages.length}/3 foto', style: const TextStyle(fontSize: 14, color: AppColors.primary, fontWeight: FontWeight.w500)),
                      ]),
                    ),
                  ),
                  if (_selectedImages.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 80,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _selectedImages.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) => Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: FutureBuilder<Uint8List>(
                                future: _selectedImages[i].readAsBytes(),
                                builder: (_, snap) => snap.hasData
                                    ? Image.memory(snap.data!, width: 80, height: 80, fit: BoxFit.cover)
                                    : Container(width: 80, height: 80, color: AppColors.surfaceVariant),
                              ),
                            ),
                            Positioned(top: 2, right: 2, child: GestureDetector(
                              onTap: () => setState(() => _selectedImages.removeAt(i)),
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
          // Submit button
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Kirim Pengumuman', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _priorityChip(String value, String label, Color color) {
    final isSelected = _priority == value;
    return GestureDetector(
      onTap: () => setState(() => _priority = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? color : AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400, color: isSelected ? color : AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}
