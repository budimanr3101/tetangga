import 'package:equatable/equatable.dart';

/// Represents a post in the Papan Warga (Community Board).
class PostModel extends Equatable {
  final String id;
  final String tenantId;
  final String authorId;
  final String authorName;
  final String authorUnit;
  final String? authorAvatarUrl;
  final String content;
  final List<String> images;
  final String? tag;
  final int commentCount;
  final int likeCount;
  final bool isLiked;
  final DateTime createdAt;

  const PostModel({
    required this.id,
    required this.tenantId,
    required this.authorId,
    required this.authorName,
    required this.authorUnit,
    this.authorAvatarUrl,
    required this.content,
    required this.images,
    this.tag,
    required this.commentCount,
    this.likeCount = 0,
    this.isLiked = false,
    required this.createdAt,
  });

  factory PostModel.fromJson(Map<String, dynamic> json) {
    return PostModel(
      id: json['id'] as String,
      tenantId: json['tenant_id'] as String,
      authorId: json['author_id'] as String,
      authorName: json['author_name'] as String,
      authorUnit: json['author_unit'] as String,
      authorAvatarUrl: json['author_avatar_url'] as String?,
      content: json['content'] as String? ?? '',
      images: List<String>.from(json['images'] as List<dynamic>? ?? []),
      tag: json['tag'] as String?,
      commentCount: json['comment_count'] as int? ?? 0,
      likeCount: json['like_count'] as int? ?? 0,
      isLiked: json['is_liked'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tenant_id': tenantId,
      'author_id': authorId,
      'author_name': authorName,
      'author_unit': authorUnit,
      'content': content,
      'images': images,
      'tag': tag,
      'comment_count': commentCount,
      'like_count': likeCount,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Create a copy with updated like state.
  PostModel copyWithLike({required bool isLiked, required int likeCount}) {
    return PostModel(
      id: id,
      tenantId: tenantId,
      authorId: authorId,
      authorName: authorName,
      authorUnit: authorUnit,
      content: content,
      images: images,
      tag: tag,
      commentCount: commentCount,
      likeCount: likeCount,
      isLiked: isLiked,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        tenantId,
        authorId,
        authorName,
        authorUnit,
        content,
        images,
        tag,
        commentCount,
        likeCount,
        isLiked,
        createdAt,
      ];
}
