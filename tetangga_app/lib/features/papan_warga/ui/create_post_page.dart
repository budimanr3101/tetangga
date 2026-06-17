import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/core/widgets/user_avatar.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Facebook-style dark compose page — large text, avatar header,
/// colour-coded action rows, inline media, bottom pill tags.
class CreatePostPage extends StatefulWidget {
  final List<String> availableTags;

  CreatePostPage({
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
  String _selectedTag = 'info';
  bool _isSubmitting = false;
  final List<XFile> _selectedImages = [];

  String? _avatarUrl;
  String? _displayName;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('display_name, avatar_url')
          .eq('id', user.id)
          .single();
      if (mounted) {
        setState(() {
          _displayName = profile['display_name'] as String?;
          _avatarUrl = profile['avatar_url'] as String?;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _submitPost() async {
    final content = _contentController.text.trim();
    if (content.isEmpty && _selectedImages.isEmpty) return;

    setState(() => _isSubmitting = true);

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;

      final profile = await client
          .from('profiles')
          .select('display_name, unit_label, tenant_id')
          .eq('id', userId)
          .single();

      List<String> imageUrls = [];
      for (final image in _selectedImages) {
        try {
          final bytes = await image.readAsBytes();
          final ext = image.name.split('.').last;
          final path =
              'posts/$userId/${DateTime.now().millisecondsSinceEpoch}_${imageUrls.length}.$ext';
          await client.storage
              .from('post-images')
              .uploadBinary(
                path,
                bytes,
                fileOptions: FileOptions(upsert: true),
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

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      _showSnack('Gagal mengirim: ${e.toString()}', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : null,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _pickImages() async {
    if (_selectedImages.length >= 3) {
      _showSnack('Maksimal 3 gambar');
      return;
    }
    final images = await showMultiImageSourcePicker(
      context,
      maxImages: 3 - _selectedImages.length,
    );
    if (images.isNotEmpty) {
      setState(() {
        final remaining = 3 - _selectedImages.length;
        _selectedImages.addAll(images.take(remaining));
      });
    }
  }

  bool get _canPost {
    final text = _contentController.text.trim();
    return text.isNotEmpty || _selectedImages.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(
            Icons.close,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        centerTitle: true,
        title: Text(
          'Buat postingan',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        actions: [SizedBox.shrink()],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Container(
            height: 0.5,
            color: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
          ),
        ),
      ),
      bottomNavigationBar: _buildSubmitBar(),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── Author header ───
            Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(
                children: [
                  _buildAvatar(),
                  SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _displayName ?? 'Anda',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      SizedBox(height: 4),
                      _PrivacyPill(),
                    ],
                  ),
                ],
              ),
            ),

            // ─── Text area ───
            Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextFormField(
                controller: _contentController,
                onChanged: (_) => setState(() {}),
                maxLines: null,
                minLines: 5,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(
                  fontSize: 15,
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.2,
                  height: 1.5,
                ),
                cursorColor: AppColors.primary,
                decoration: InputDecoration(
                  hintText: 'Apa yang sedang Anda pikirkan?',
                  hintStyle: TextStyle(
                    color: Theme.of(context).hintColor,
                    fontSize: 14,
                  ),
                  filled: true,
                  fillColor: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: Theme.of(context).dividerColor,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: Theme.of(context).dividerColor,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.8),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),

            // ─── Inline media previews ───
            _buildMediaRow(),
            SizedBox(height: 8),

            // ─── Action rows (FB style) ───
            _ActionTile(
              icon: Icons.image,
              label: 'Foto/Video',
              color: Color(0xFF45BD62), // Facebook green
              onTap: _pickImages,
              trailing: _selectedImages.isNotEmpty
                  ? Text(
                      '${_selectedImages.length}/3',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(
                          context,
                        ).hintColor.withValues(alpha: 0.8),
                      ),
                    )
                  : null,
            ),
            Divider(
              height: 1,
              indent: 56,
              color: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.25),
            ),
            _ActionTile(
              icon: Icons.label,
              label: 'Kategori',
              color: Color(0xFFF5A623), // orange
              onTap: _showTagPicker,
              trailing: Container(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _selectedTag[0].toUpperCase() + _selectedTag.substring(1),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down,
                      size: 14,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ),
            ),
            Divider(
              height: 1,
              indent: 56,
              color: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.25),
            ),
          ],
        ),
      ),
    );
  }

  void _showTagPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(ctx).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Theme.of(
                          ctx,
                        ).dividerColor.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Pilih Kategori',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(ctx).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...widget.availableTags.map((tag) {
                    final isSelected = tag == _selectedTag;
                    return ListTile(
                      tileColor: Colors.transparent,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSelected
                              ? AppColors.primary
                              : Theme.of(
                                  ctx,
                                ).dividerColor.withValues(alpha: 0.3),
                        ),
                      ),
                      title: Text(
                        tag[0].toUpperCase() + tag.substring(1),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: Theme.of(ctx).colorScheme.onSurface,
                        ),
                      ),
                      trailing: isSelected
                          ? Icon(
                              Icons.check,
                              size: 18,
                              color: AppColors.primary,
                            )
                          : null,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        setState(() => _selectedTag = tag);
                      },
                    );
                  }),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ─── helpers ───

  Widget _buildAvatar() {
    return UserAvatar(
      imageUrl: _avatarUrl,
      name: _displayName ?? '',
      size: 42,
      fontSize: 16,
    );
  }

  Widget _buildMediaRow() {
    if (_selectedImages.isEmpty) return SizedBox.shrink();

    return SizedBox(
      height: 116,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 16),
        itemCount:
            _selectedImages.length + (_selectedImages.length < 3 ? 1 : 0),
        separatorBuilder: (_, __) => SizedBox(width: 10),
        itemBuilder: (_, i) {
          if (i == _selectedImages.length) {
            return _AddPhotoThumb(onTap: _pickImages);
          }
          return _PhotoThumb(
            image: _selectedImages[i],
            onRemove: () => setState(() => _selectedImages.removeAt(i)),
          );
        },
      ),
    );
  }

  Widget _buildSubmitBar() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              onPressed: _canPost && !_isSubmitting ? _submitPost : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                disabledBackgroundColor: AppColors.primary.withValues(
                  alpha: 0.25,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: _isSubmitting
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      'Kirim Postingan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivacyPill extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.public,
            size: 12,
            color: Theme.of(context).hintColor.withValues(alpha: 0.8),
          ),
          SizedBox(width: 4),
          Text(
            'Publik',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).hintColor.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final Widget? trailing;

  _ActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        highlightColor: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 24, color: color),
              SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
              if (trailing == null)
                Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: Theme.of(context).hintColor.withValues(alpha: 0.6),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoThumb extends StatelessWidget {
  final XFile image;
  final VoidCallback onRemove;

  _PhotoThumb({required this.image, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: FutureBuilder<Uint8List>(
            future: image.readAsBytes(),
            builder: (_, snap) {
              if (snap.hasData) {
                return Image.memory(
                  snap.data!,
                  width: 116,
                  height: 116,
                  fit: BoxFit.cover,
                );
              }
              return Container(
                width: 116,
                height: 116,
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              );
            },
          ),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}

class _AddPhotoThumb extends StatelessWidget {
  final VoidCallback onTap;

  _AddPhotoThumb({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 116,
        height: 116,
        decoration: BoxDecoration(
          color: Theme.of(
            context,
          ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              size: 28,
              color: Theme.of(context).hintColor.withValues(alpha: 0.7),
            ),
            SizedBox(height: 4),
            Text(
              'Tambah',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).hintColor.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
