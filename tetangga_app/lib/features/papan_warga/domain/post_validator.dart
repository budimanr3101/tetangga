import 'package:equatable/equatable.dart';

/// Result of post validation.
class PostValidationResult extends Equatable {
  final bool isValid;
  final List<String> errors;

  const PostValidationResult({
    required this.isValid,
    required this.errors,
  });

  @override
  List<Object?> get props => [isValid, errors];
}

/// Validates post content before creation.
class PostValidator {
  const PostValidator._();

  /// Validate post data.
  ///
  /// Rules:
  /// - Content or images must be provided (at least one)
  /// - Maximum 3 images allowed
  /// - Tag must be in [validTags] list if provided
  static PostValidationResult validate({
    String? content,
    List<String>? images,
    String? tag,
    List<String> validTags = const [],
  }) {
    final errors = <String>[];

    final hasContent = content != null && content.trim().isNotEmpty;
    final hasImages = images != null && images.isNotEmpty;

    // Content or images required
    if (!hasContent && !hasImages) {
      errors.add('Konten atau gambar wajib diisi');
    }

    // Max 3 images
    if (images != null && images.length > 3) {
      errors.add('Maksimal 3 gambar yang diperbolehkan');
    }

    // Tag must be valid
    if (tag != null && tag.isNotEmpty && validTags.isNotEmpty) {
      if (!validTags.contains(tag)) {
        errors.add('Tag tidak valid');
      }
    }

    return PostValidationResult(
      isValid: errors.isEmpty,
      errors: errors,
    );
  }
}
