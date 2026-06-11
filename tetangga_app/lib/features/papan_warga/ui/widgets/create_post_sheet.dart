import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import 'package:tetangga_app/core/storage/media_picker_service.dart';
import 'package:tetangga_app/core/storage/storage_service.dart';
import 'package:tetangga_app/features/papan_warga/bloc/create_post_bloc.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Bottom sheet for creating a new post.
///
/// Provides a text field for content, tag selector chips,
/// image picker button (max 3), and submit button.
class CreatePostSheet extends StatefulWidget {
  final List<String> availableTags;
  final MediaPickerService mediaPickerService;
  final String tenantId;

   CreatePostSheet({
    super.key,
    required this.availableTags,
    required this.mediaPickerService,
    required this.tenantId,
  });

  @override
  State<CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends State<CreatePostSheet> {
  final _contentController = TextEditingController();
  String? _selectedTag;
  final List<_PickedImageData> _pickedImages = [];
  bool _isUploading = false;

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<CreatePostBloc, CreatePostState>(
      listener: (context, state) {
        if (state is CreatePostSuccess) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
             SnackBar(content: Text('Postingan berhasil dibuat')),
          );
        } else if (state is CreatePostError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message)),
          );
        }
      },
      child: Container(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        decoration:  BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
               SizedBox(height: 16),
              // Title
               Text(
                'Buat Postingan',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
               SizedBox(height: 16),
              // Content field
              TextField(
                controller: _contentController,
                maxLines: 5,
                minLines: 3,
                decoration:  InputDecoration(
                  hintText: 'Apa yang ingin Anda bagikan?',
                  hintStyle: TextStyle(color: Theme.of(context).hintColor),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                    borderSide: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                    borderSide: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                ),
              ),
               SizedBox(height: 12),
              // Tag selector
              if (widget.availableTags.isNotEmpty) ...[
                 Text(
                  'Tag',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                 SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: widget.availableTags.map((tag) {
                    final isSelected = _selectedTag == tag;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedTag = isSelected ? null : tag;
                        });
                      },
                      child: Container(
                        padding:  EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        constraints:  BoxConstraints(minHeight: 44),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.1)
                               : Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                 : Theme.of(context).dividerColor,
                          ),
                        ),
                        child: Text(
                          tag,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isSelected
                                ? AppColors.primary
                                : Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                 SizedBox(height: 12),
              ],
              // Image preview grid
              if (_pickedImages.isNotEmpty) ...[
                SizedBox(
                  height: 80,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _pickedImages.length,
                    separatorBuilder: (_, __) =>  SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final img = _pickedImages[index];
                      return Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              img.bytes,
                              width: 80,
                              height: 80,
                              fit: BoxFit.cover,
                            ),
                          ),
                          // Remove button
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _pickedImages.removeAt(index);
                                });
                              },
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                                  shape: BoxShape.circle,
                                ),
                                child:  Icon(
                                  Icons.close,
                                  size: 14,
                                  color: AppColors.onPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                 SizedBox(height: 12),
              ],
              // Image picker row
              Row(
                children: [
                  GestureDetector(
                    onTap: _pickedImages.length < 3 && !_isUploading
                        ? _pickImage
                        : null,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Icon(
                        Icons.image_outlined,
                        color: _pickedImages.length < 3
                            ? Theme.of(context).colorScheme.onSurfaceVariant
                            : Theme.of(context).hintColor,
                        size: 20,
                      ),
                    ),
                  ),
                   SizedBox(width: 8),
                  Text(
                    '${_pickedImages.length}/3 gambar',
                    style:  TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (_isUploading) ...[
                     SizedBox(width: 8),
                     SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                     SizedBox(width: 6),
                     Text(
                      'Mengunggah...',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                  ],
                ],
              ),
               SizedBox(height: 16),
              // Submit button
              BlocBuilder<CreatePostBloc, CreatePostState>(
                builder: (context, state) {
                  final isLoading = state is CreatePostLoading;
                  return SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: isLoading || _isUploading ? null : _submitPost,
                      child: isLoading
                          ?  SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.onPrimary,
                              ),
                            )
                          :  Text('Kirim'),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickImage() async {
    final remaining = 3 - _pickedImages.length;
    if (remaining <= 0) return;

    // Show source picker (camera or gallery)
    final source = await MediaPickerService.showSourcePicker(context);
    if (source == null || !mounted) return;

    try {
      if (source == ImageSource.gallery && remaining > 1) {
        // Pick multiple from gallery
        final images = await widget.mediaPickerService.pickMultipleImages(
          maxCount: remaining,
          imageQuality: 80,
        );

        if (images.isEmpty || !mounted) return;

        setState(() {
          for (final img in images) {
            if (_pickedImages.length < 3) {
              _pickedImages.add(_PickedImageData(
                bytes: img.bytes,
                media: img,
              ));
            }
          }
        });
      } else {
        // Pick single (camera or gallery with 1 slot remaining)
        final image = await widget.mediaPickerService.pickImage(source: source);
        if (image == null || !mounted) return;

        setState(() {
          _pickedImages.add(_PickedImageData(
            bytes: image.bytes,
            media: image,
          ));
        });
      }
    } on StorageServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _submitPost() async {
    // Upload images first, then submit
    setState(() => _isUploading = true);

    try {
      final List<String> imageUrls = [];

      for (final img in _pickedImages) {
        final url = await widget.mediaPickerService.uploadImage(
          media: img.media,
          bucket: StorageBuckets.postImages,
          tenantId: widget.tenantId,
        );
        imageUrls.add(url);
      }

      if (!mounted) return;

      setState(() => _isUploading = false);

      context.read<CreatePostBloc>().add(SubmitPostEvent(
            content: _contentController.text,
            images: imageUrls,
            tag: _selectedTag,
          ));
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengunggah gambar: ${e.toString()}')),
      );
    }
  }
}

/// Internal data class for holding picked image bytes and metadata.
class _PickedImageData {
  final Uint8List bytes;
  final PickedMedia media;

   _PickedImageData({
    required this.bytes,
    required this.media,
  });
}
