import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/pengumuman/bloc/create_announcement_bloc.dart';
import 'package:tetangga_app/features/pengumuman/data/models/announcement_model.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Bottom sheet for creating a new announcement.
///
/// Provides fields for title, body, priority selection (chips),
/// and an attachment button. Only accessible to admin/super_admin.
class CreateAnnouncementSheet extends StatefulWidget {
  const CreateAnnouncementSheet({super.key});

  @override
  State<CreateAnnouncementSheet> createState() =>
      _CreateAnnouncementSheetState();
}

class _CreateAnnouncementSheetState extends State<CreateAnnouncementSheet> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  AnnouncementPriority _selectedPriority = AnnouncementPriority.normal;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();

    if (title.isEmpty || body.isEmpty) return;

    context.read<CreateAnnouncementBloc>().add(
          SubmitAnnouncementEvent(
            title: title,
            body: body,
            priority: _selectedPriority,
          ),
        );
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
              // Attachment button
              OutlinedButton.icon(
                onPressed: () {
                  // Attachment handling — placeholder for file picker
                },
                icon: const Icon(Icons.attach_file, size: 18),
                label: const Text('Lampirkan File'),
              ),
              const SizedBox(height: 16),
              // Submit button
              BlocBuilder<CreateAnnouncementBloc, CreateAnnouncementState>(
                builder: (context, state) {
                  final isLoading = state is CreateAnnouncementLoading;
                  return FilledButton(
                    onPressed: isLoading ? null : _submit,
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
