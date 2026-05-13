import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/core/storage/media_picker_service.dart';
import 'package:tetangga_app/core/storage/storage_service.dart';
import 'package:tetangga_app/features/pengumuman/bloc/create_announcement_bloc.dart';
import 'package:tetangga_app/features/pengumuman/data/models/announcement_model.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Bottom sheet for creating a new announcement.
///
/// Provides fields for title, body, priority selection (chips),
/// and an attachment button. Only accessible to admin/super_admin.
class CreateAnnouncementSheet extends StatefulWidget {
  final MediaPickerService mediaPickerService;
  final String tenantId;

  const CreateAnnouncementSheet({
    super.key,
    required this.mediaPickerService,
    required this.tenantId,
  });

  @override
  State<CreateAnnouncementSheet> createState() =>
      _CreateAnnouncementSheetState();
}

class _CreateAnnouncementSheetState extends State<CreateAnnouncementSheet> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  AnnouncementPriority _selectedPriority = AnnouncementPriority.normal;
  final List<_AttachmentData> _attachments = [];
  bool _isUploading = false;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _submit() async {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();

    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Judul dan isi pengumuman wajib diisi')),
      );
      return;
    }

    // Upload attachments first
    setState(() => _isUploading = true);

    try {
      final List<Map<String, dynamic>> uploadedAttachments = [];

      for (final attachment in _attachments) {
        final result = await widget.mediaPickerService.uploadAttachment(
          media: attachment.media,
          bucket: StorageBuckets.announcementAttachments,
          tenantId: widget.tenantId,
        );
        uploadedAttachments.add(result);
      }

      if (!mounted) return;

      setState(() => _isUploading = false);

      context.read<CreateAnnouncementBloc>().add(
            SubmitAnnouncementEvent(
              title: title,
              body: body,
              attachments: uploadedAttachments,
              priority: _selectedPriority,
            ),
          );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengunggah lampiran: ${e.toString()}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<CreateAnnouncementBloc, CreateAnnouncementState>(
      listener: (context, state) {
        if (state is CreateAnnouncementSuccess) {
          Navigator.of(context).pop(true);
        } else if (state is CreateAnnouncementError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: AppColors.error,
            ),
          );
        }
      },
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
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
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Title
              const Text(
                'Buat Pengumuman',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              // Title field
              const Text(
                'Judul',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                  hintText: 'Judul pengumuman',
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              // Body field
              const Text(
                'Isi Pengumuman',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _bodyController,
                decoration: const InputDecoration(
                  hintText: 'Tulis isi pengumuman...',
                ),
                maxLines: 5,
                minLines: 3,
                textInputAction: TextInputAction.newline,
              ),
              const SizedBox(height: 16),
              // Priority selector
              const Text(
                'Prioritas',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  _buildPriorityChip(
                    label: 'Normal',
                    priority: AnnouncementPriority.normal,
                    color: AppColors.primary,
                  ),
                  _buildPriorityChip(
                    label: 'Penting',
                    priority: AnnouncementPriority.important,
                    color: AppColors.secondary,
                  ),
                  _buildPriorityChip(
                    label: 'Darurat',
                    priority: AnnouncementPriority.urgent,
                    color: AppColors.error,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Attachments list
              if (_attachments.isNotEmpty) ...[
                const Text(
                  'Lampiran',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                ..._attachments.asMap().entries.map((entry) {
                  final index = entry.key;
                  final attachment = entry.value;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          attachment.isImage
                              ? Icons.image_outlined
                              : Icons.attach_file,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                attachment.fileName,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${attachment.media.sizeInMB.toStringAsFixed(1)} MB',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _attachments.removeAt(index);
                            });
                          },
                          child: const Icon(
                            Icons.close,
                            size: 18,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 8),
              ],
              // Attachment button
              OutlinedButton.icon(
                onPressed: _isUploading ? null : _pickAttachment,
                icon: _isUploading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      )
                    : const Icon(Icons.attach_file, size: 18),
                label: Text(_isUploading ? 'Mengunggah...' : 'Lampirkan File'),
              ),
              const SizedBox(height: 16),
              // Submit button
              BlocBuilder<CreateAnnouncementBloc, CreateAnnouncementState>(
                builder: (context, state) {
                  final isLoading = state is CreateAnnouncementLoading;
                  return FilledButton(
                    onPressed: isLoading || _isUploading ? null : _submit,
                    child: isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onPrimary,
                            ),
                          )
                        : const Text('Kirim Pengumuman'),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAttachment() async {
    // For announcements, allow images from gallery/camera
    final source = await MediaPickerService.showSourcePicker(context);
    if (source == null || !mounted) return;

    try {
      final media = await widget.mediaPickerService.pickImage(
        source: source,
        imageQuality: 85,
      );

      if (media == null || !mounted) return;

      setState(() {
        _attachments.add(_AttachmentData(
          fileName: media.fileName,
          media: media,
          isImage: true,
        ));
      });
    } on StorageServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Widget _buildPriorityChip({
    required String label,
    required AnnouncementPriority priority,
    required Color color,
  }) {
    final isSelected = _selectedPriority == priority;
    return GestureDetector(
      onTap: () => setState(() => _selectedPriority = priority),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: const BoxConstraints(minHeight: 44),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.1) : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? color : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: isSelected ? color : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// Internal data class for holding attachment info.
class _AttachmentData {
  final String fileName;
  final PickedMedia media;
  final bool isImage;

  const _AttachmentData({
    required this.fileName,
    required this.media,
    required this.isImage,
  });
}
