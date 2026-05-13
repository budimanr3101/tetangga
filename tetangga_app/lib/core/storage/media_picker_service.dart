import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import 'package:tetangga_app/core/storage/storage_service.dart';

/// Represents a picked file with its metadata.
class PickedMedia {
  final String fileName;
  final Uint8List bytes;
  final String mimeType;

  const PickedMedia({
    required this.fileName,
    required this.bytes,
    required this.mimeType,
  });

  /// File size in bytes.
  int get sizeInBytes => bytes.lengthInBytes;

  /// File size in MB (for display).
  double get sizeInMB => sizeInBytes / (1024 * 1024);
}

/// Service for picking images from gallery/camera and uploading to storage.
///
/// Wraps [ImagePicker] and [StorageService] to provide a unified
/// pick-and-upload flow with validation.
class MediaPickerService {
  final ImagePicker _picker;
  final StorageService _storageService;
  static const _uuid = Uuid();

  MediaPickerService({
    required StorageService storageService,
    ImagePicker? picker,
  })  : _storageService = storageService,
        _picker = picker ?? ImagePicker();

  /// Pick a single image from gallery or camera.
  ///
  /// Returns null if user cancels.
  /// Validates file size (max 5MB).
  Future<PickedMedia?> pickImage({
    required ImageSource source,
    int maxWidth = 1920,
    int maxHeight = 1920,
    int imageQuality = 80,
  }) async {
    final XFile? file = await _picker.pickImage(
      source: source,
      maxWidth: maxWidth.toDouble(),
      maxHeight: maxHeight.toDouble(),
      imageQuality: imageQuality,
    );

    if (file == null) return null;

    final bytes = await file.readAsBytes();

    if (bytes.lengthInBytes > maxFileSizeBytes) {
      throw const StorageServiceException(
        'Ukuran gambar melebihi batas maksimal 5 MB',
      );
    }

    final mimeType = _getMimeType(file.name);

    return PickedMedia(
      fileName: file.name,
      bytes: bytes,
      mimeType: mimeType,
    );
  }

  /// Pick multiple images from gallery.
  ///
  /// Returns empty list if user cancels.
  /// [maxCount] limits how many images can be selected.
  Future<List<PickedMedia>> pickMultipleImages({
    int maxCount = 3,
    int maxWidth = 1920,
    int maxHeight = 1920,
    int imageQuality = 80,
  }) async {
    final List<XFile> files = await _picker.pickMultiImage(
      maxWidth: maxWidth.toDouble(),
      maxHeight: maxHeight.toDouble(),
      imageQuality: imageQuality,
    );

    if (files.isEmpty) return [];

    // Limit to maxCount
    final selected = files.take(maxCount).toList();
    final List<PickedMedia> results = [];

    for (final file in selected) {
      final bytes = await file.readAsBytes();

      if (bytes.lengthInBytes > maxFileSizeBytes) {
        // Skip files that are too large
        continue;
      }

      results.add(PickedMedia(
        fileName: file.name,
        bytes: bytes,
        mimeType: _getMimeType(file.name),
      ));
    }

    return results;
  }

  /// Upload a picked media file to Supabase Storage.
  ///
  /// Returns the public URL of the uploaded file.
  Future<String> uploadImage({
    required PickedMedia media,
    required String bucket,
    required String tenantId,
  }) async {
    final ext = _getExtension(media.fileName);
    final path = '$tenantId/${_uuid.v4()}.$ext';

    await _storageService.upload(
      bucket: bucket,
      path: path,
      fileBytes: media.bytes,
      contentType: media.mimeType,
    );

    // Return the signed URL for display
    final url = await _storageService.getSignedUrl(
      bucket: bucket,
      path: path,
      expiresIn: 365 * 24 * 3600, // 1 year
    );

    return url;
  }

  /// Upload a picked file (PDF, etc.) to Supabase Storage.
  ///
  /// Returns a map with 'url' and 'name' for the attachment record.
  Future<Map<String, dynamic>> uploadAttachment({
    required PickedMedia media,
    required String bucket,
    required String tenantId,
  }) async {
    final ext = _getExtension(media.fileName);
    final path = '$tenantId/${_uuid.v4()}.$ext';

    await _storageService.upload(
      bucket: bucket,
      path: path,
      fileBytes: media.bytes,
      contentType: media.mimeType,
    );

    final url = await _storageService.getSignedUrl(
      bucket: bucket,
      path: path,
      expiresIn: 365 * 24 * 3600,
    );

    return {
      'url': url,
      'name': media.fileName,
      'type': media.mimeType,
      'size': media.sizeInBytes,
    };
  }

  /// Show a bottom sheet to choose between camera and gallery.
  static Future<ImageSource?> showSourcePicker(BuildContext context) async {
    return showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Kamera'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Galeri'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getMimeType(String fileName) {
    final ext = _getExtension(fileName).toLowerCase();
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      case 'pdf':
        return 'application/pdf';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      default:
        return 'application/octet-stream';
    }
  }

  String _getExtension(String fileName) {
    final parts = fileName.split('.');
    return parts.length > 1 ? parts.last : 'jpg';
  }
}
