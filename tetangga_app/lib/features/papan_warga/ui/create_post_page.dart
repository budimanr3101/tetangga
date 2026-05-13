import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Page for creating a new post in Papan Warga.
///
/// Form-based layout matching marketplace style:
/// AppBar + labeled fields + tag chips + photo + submit button at bottom.
class CreatePostPage extends StatefulWidget {
  final List<String> availableTags;

  const CreatePostPage({
    super.key,
    this.availableTags = const [
      'info',
      'jual-beli',
      'kehilangan',
      'diskusi',
      'keamanan',
    ],
  });

  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  final _contentController = TextEditingController();
  final _imagePicker = ImagePicker();
  String _selectedTag = 'info';
  bool _isSubmitting = false;
  final List<XFile> _selectedImages = [];

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _submitPost() async {
    final content = _contentController.text.trim();
    if (content.isEmpty && _selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Tulis sesuatu atau tambahkan gambar'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;

      final profile = await client
          .from('profiles')
          .select('display_name, unit_label, tenant_id')
          .eq('id', userId)
          .single();

      // Upload images
      List<String> imageUrls = [];
      for (final image in _selectedImages) {
        try {
          final bytes = await image.readAsBytes();
          final ext = image.name.split('.').last;
          final path = 'posts/$userId/${DateTime.now().millisecondsSinceEpoch}_${imageUrls.length}.$ext';
          await client.storage.from('post-images').uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(upsert: true),
          );
          imageUrls.add(client.storage.from('post-images').getPublicUrl(path));
        } catch (_) {}
      }

      await client.from('papan_warga_posts').insert({
        'tenant_id': profile['tenant_id'],
        'author_id': userId,
        'content': content.isNotEmpty ? content : null,
        'images': imageUrls,
        'tag': _selectedTag,
      });

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gagal mengirim: ${e.toString()}'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(title: const Text('Buat Postingan')),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Content field
                  TextField(
                    controller: _contentController,
                    maxLines: 5,
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
                    decoration: const InputDecoration(
                      labelText: 'Isi Postingan',
                      hintText: 'Apa yang ingin Anda bagikan ke tetangga?',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Tag selector
                  const Text('Kategori', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: widget.availableTags.map((tag) {
                      final isSelected = _selectedTag == tag;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedTag = tag),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: isSelected ? AppColors.primary : AppColors.border),
                          ),
                          child: Text(
                            tag,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                              color: isSelected ? AppColors.primary : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  // Photo button
                  GestureDetector(
                    onTap: () async {
                      if (_selectedImages.length >= 3) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Maksimal 3 gambar'), behavior: SnackBarBehavior.floating));
                        return;
                      }
                      final images = await showMultiImageSourcePicker(context, maxImages: 3 - _selectedImages.length);
                      if (images.isNotEmpty) {
                        setState(() {
                          final remaining = 3 - _selectedImages.length;
                          _selectedImages.addAll(images.take(remaining));
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.camera_alt_outlined, size: 20, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Text(
                            _selectedImages.isEmpty ? 'Tambah Foto' : '${_selectedImages.length}/3 foto',
                            style: const TextStyle(fontSize: 14, color: AppColors.primary, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Image previews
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
                            Positioned(
                              top: 2,
                              right: 2,
                              child: GestureDetector(
                                onTap: () => setState(() => _selectedImages.removeAt(i)),
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                  child: const Icon(Icons.close, size: 12, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Submit button at bottom
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _isSubmitting ? null : _submitPost,
                child: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Kirim Postingan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
