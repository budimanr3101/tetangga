import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Maximum allowed file size in bytes (5 MB).
const int maxFileSizeBytes = 5 * 1024 * 1024;

/// Available storage buckets.
abstract class StorageBuckets {
  static const String postImages = 'post-images';
  static const String announcementAttachments = 'announcement-attachments';
  static const String paymentProofs = 'payment-proofs';
  static const String avatars = 'avatars';
}

/// Abstract interface for file storage operations.
///
/// Wraps the underlying storage provider (Supabase Storage) and
/// provides file size validation and signed URL generation.
abstract class StorageService {
  /// Upload a file to the specified bucket.
  ///
  /// Returns the path of the uploaded file within the bucket.
  /// Throws [StorageException] if the file exceeds [maxFileSizeBytes].
  Future<String> upload({
    required String bucket,
    required String path,
    required Uint8List fileBytes,
    String? contentType,
  });

  /// Get a signed URL for temporary access to a file.
  ///
  /// [expiresIn] defaults to 1 hour (3600 seconds).
  Future<String> getSignedUrl({
    required String bucket,
    required String path,
    int expiresIn = 3600,
  });

  /// Delete a file from the specified bucket.
  Future<void> delete({
    required String bucket,
    required String path,
  });
}

/// Exception thrown when a storage operation fails.
class StorageServiceException implements Exception {
  final String message;
  const StorageServiceException(this.message);

  @override
  String toString() => 'StorageServiceException: $message';
}

/// Supabase-backed implementation of [StorageService].
class SupabaseStorageService implements StorageService {
  final SupabaseClient _client;

  SupabaseStorageService(this._client);

  @override
  Future<String> upload({
    required String bucket,
    required String path,
    required Uint8List fileBytes,
    String? contentType,
  }) async {
    // Validate file size
    if (fileBytes.lengthInBytes > maxFileSizeBytes) {
      throw const StorageServiceException(
        'File size exceeds maximum allowed size of 5 MB',
      );
    }

    final storage = _client.storage.from(bucket);
    final uploadPath = await storage.uploadBinary(
      path,
      fileBytes,
      fileOptions: FileOptions(contentType: contentType),
    );

    return uploadPath;
  }

  @override
  Future<String> getSignedUrl({
    required String bucket,
    required String path,
    int expiresIn = 3600,
  }) async {
    final storage = _client.storage.from(bucket);
    final url = await storage.createSignedUrl(path, expiresIn);
    return url;
  }

  @override
  Future<void> delete({
    required String bucket,
    required String path,
  }) async {
    final storage = _client.storage.from(bucket);
    await storage.remove([path]);
  }
}
