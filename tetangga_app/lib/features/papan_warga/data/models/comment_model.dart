import 'package:equatable/equatable.dart';

/// Represents a comment on a Papan Warga post.
class CommentModel extends Equatable {
  final String id;
  final String postId;
  final String tenantId;
  final String authorId;
  final String authorName;
  final String authorUnit;
  final String? authorAvatarUrl;
  final String content;
  final DateTime createdAt;

  const CommentModel({
    required this.id,
    required this.postId,
    required this.tenantId,
    required this.authorId,
    required this.authorName,
    required this.authorUnit,
    this.authorAvatarUrl,
    required this.content,
    required this.createdAt,
  });

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    return CommentModel(
      id: json['id'] as String,
      postId: json['post_id'] as String,
      tenantId: json['tenant_id'] as String,
      authorId: json['author_id'] as String,
      authorName: json['author_name'] as String? ?? 'Anonim',
      authorUnit: json['author_unit'] as String? ?? '',
      authorAvatarUrl: json['author_avatar_url'] as String?,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'post_id': postId,
      'tenant_id': tenantId,
      'author_id': authorId,
      'author_name': authorName,
      'author_unit': authorUnit,
      'content': content,
      'created_at': createdAt.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [
        id,
        postId,
        tenantId,
        authorId,
        authorName,
        authorUnit,
        content,
        createdAt,
      ];
}
