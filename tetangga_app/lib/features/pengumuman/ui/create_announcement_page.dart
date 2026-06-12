import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Modern page for creating a new announcement (admin only).
///
/// Premium form with priority chips, pin toggle, photo picker,
/// and modern bottom-sticky submit bar.
class CreateAnnouncementPage extends StatefulWidget {
  const CreateAnnouncementPage({super.key});

  @override
  State<CreateAnnouncementPage> createState() => _CreateAnnouncementPageState();
}

class _CreateAnnouncementPageState extends State<CreateAnnouncementPage> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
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
      final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();

      List<Map<String, dynamic>> attachments = [];
      for (var i = 0; i < _selectedImages.length; i++) {
        final image = _selectedImages[i];
        try {
          final bytes = await image.readAsBytes();
          final ext = image.name.contains('.') ? image.name.split('.').last : 'jpg';
          final path = 'announcements/$userId/${DateTime.now().millisecondsSinceEpoch}_${i}.${ext.isEmpty ? 'jpg' : ext}';
          await client.storage.from('post-images').uploadBinary(
            path,
            bytes,
          );
          final url = client.storage.from('post-images').getPublicUrl(path);
          attachments.add(<String, dynamic>{'url': url, 'filename': image.name, 'type': 'image'});
        } catch (uploadErr) {
          if (mounted) _showSnack('Gagal upload foto ke-${i + 1}: $uploadErr');
          setState(() => _isSubmitting = false);
          return;
        }
      }

      await client.from('pengumuman_announcements').insert({
        'tenant_id': profile['tenant_id'],
        'author_id': userId,
        'title': title,
        'body': body,
        'priority': _priority,
        'is_pinned': _isPinned,
        'attachments': attachments,
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _showSnack('Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      shape:  RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      duration:  Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title:  Text(
          'Buat Pengumuman',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface, letterSpacing: 0.2),
        ),
        iconTheme:  IconThemeData(color: Theme.of(context).colorScheme.onSurface),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding:  EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  TextField(
                    controller: _titleController,
                    style:  TextStyle(fontSize: 16, color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w600),
                    decoration: _inputDecoration('Judul Pengumuman', 'Pemadaman listrik besok'),
                  ),
                   SizedBox(height: 14),
                  // Body
                  TextField(
                    controller: _bodyController,
                    maxLines: 6,
                    style:  TextStyle(fontSize: 15, color: Theme.of(context).colorScheme.onSurface, height: 1.6),
                    decoration: _inputDecoration('Isi Pengumuman', 'Tulis detail pengumuman...').copyWith(alignLabelWithHint: true),
                  ),
                   SizedBox(height: 20),
                  // Priority
                   Text('Prioritas', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface)),
                   SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _priorityChip('normal', 'Normal', AppColors.primary),
                      _priorityChip('important', 'Penting', AppColors.secondary),
                      _priorityChip('urgent', 'Darurat', AppColors.error),
                    ],
                  ),
                   SizedBox(height: 20),
                  // Pin toggle
                  Container(
                    padding:  EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _isPinned ? AppColors.primary.withValues(alpha: 0.4)  : Theme.of(context).dividerColor),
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
                          child: Icon(
                            _isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                            size: 18,
                            color: AppColors.primary,
                          ),
                        ),
                         SizedBox(width: 12),
                         Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Sematkan di Beranda', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface)),
                              SizedBox(height: 2),
                              Text('Pengumuman akan muncul di banner Papan Warga', style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                            ],
                          ),
                        ),
                        Switch(
                          value: _isPinned,
                          onChanged: (v) => setState(() => _isPinned = v),
                          activeTrackColor: AppColors.primary,
                          activeThumbColor: Colors.white,
                        ),
                      ],
                    ),
                  ),
                   SizedBox(height: 20),
                  // Photos
                  Row(
                    children: [
                       Text('Foto Lampiran', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface)),
                       SizedBox(width: 6),
                      Text('(${_selectedImages.length}/3)', style:  TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                    ],
                  ),
                   SizedBox(height: 10),
                  if (_selectedImages.isNotEmpty) ...[
                    SizedBox(
                      height: 88,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _selectedImages.length,
                        separatorBuilder: (_, _) =>  SizedBox(width: 8),
                        itemBuilder: (_, i) => Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: FutureBuilder<Uint8List>(
                                future: _selectedImages[i].readAsBytes(),
                                builder: (_, snap) => snap.hasData
                                    ? Image.memory(snap.data!, width: 88, height: 88, fit: BoxFit.cover)
                                    : Container(width: 88, height: 88, color: Theme.of(context).colorScheme.surfaceContainerHighest),
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: GestureDetector(
                                onTap: () => setState(() => _selectedImages.removeAt(i)),
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration:  BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                  child:  Icon(Icons.close, size: 12, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                     SizedBox(height: 12),
                  ],
                  if (_selectedImages.length < 3)
                    GestureDetector(
                      onTap: () async {
                        if (_selectedImages.length >= 3) return;
                        final imgs = await showMultiImageSourcePicker(context, maxImages: 3 - _selectedImages.length);
                        if (imgs.isNotEmpty) setState(() => _selectedImages.addAll(imgs.take(3 - _selectedImages.length)));
                      },
                      child: Container(
                        padding:  EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Theme.of(context).dividerColor),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.camera_alt_outlined, size: 20, color: AppColors.primary),
                             SizedBox(width: 8),
                            Text(
                              _selectedImages.isEmpty ? 'Tambah Foto' : 'Tambah Foto Lagi',
                              style:  TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.primary),
                            ),
                          ],
                        ),
                      ),
                    ),
                   SizedBox(height: 24),
                ],
              ),
            ),
          ),
          // Submit bar
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(top: BorderSide(color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3))),
            ),
            child: SafeArea(
              child: Padding(
                padding:  EdgeInsets.fromLTRB(16, 10, 16, 16),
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
                        ?  SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                        :  Text('Kirim Pengumuman', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, String hint) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle:  TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
      hintStyle:  TextStyle(color: Theme.of(context).hintColor, fontSize: 14),
      filled: true,
      fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide:  BorderSide(color: Theme.of(context).dividerColor)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide:  BorderSide(color: Theme.of(context).dividerColor)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide:  BorderSide(color: AppColors.primary, width: 1.5),
      ),
      contentPadding:  EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  Widget _priorityChip(String value, String label, Color color) {
    final isSelected = _priority == value;
    return GestureDetector(
      onTap: () => setState(() => _priority = value),
      child: Container(
        padding:  EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        constraints:  BoxConstraints(minHeight: 44),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.12)  : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? color  : Theme.of(context).dividerColor, width: isSelected ? 1.5 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
             SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? color : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
