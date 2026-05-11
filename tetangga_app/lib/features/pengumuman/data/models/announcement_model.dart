import 'package:equatable/equatable.dart';

/// Priority level for announcements.
enum AnnouncementPriority {
  normal,
  important,
  urgent;

  String toJson() => name;

  static AnnouncementPriority fromJson(String value) {
    return AnnouncementPriority.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AnnouncementPriority.normal,
    );
  }
}

/// Represents a file attachment on an announcement.
class AttachmentModel extends Equatable {
  final String url;
  final String filename;
  final String type;

  const AttachmentModel({
    required this.url,
    required this.filename,
    required this.type,
  });

  factory AttachmentModel.fromJson(Map<String, dynamic> json) {
    return AttachmentModel(
      url: json['url'] as String,
      filename: json['filename'] as String,
      type: json['type'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'url': url,
      'filename': filename,
      'type': type,
    };
  }

  @override
  List<Object?> get props => [url, filename, type];
}

/// Represents an official announcement in the Pengumuman module.
class AnnouncementModel extends Equatable {
  final String id;
  final String tenantId;
  final String authorId;
  final String authorName;
  final String title;
  final String body;
  final List<AttachmentModel> attachments;
  final AnnouncementPriority priority;
  final bool isPinned;
  final int readCount;
  final int totalRecipients;
  final DateTime createdAt;

  const AnnouncementModel({
    required this.id,
    required this.tenantId,
    required this.authorId,
    required this.authorName,
    required this.title,
    required this.body,
    required this.attachments,
    required this.priority,
    required this.isPinned,
    required this.readCount,
    required this.totalRecipients,
    required this.createdAt,
  });

  factory AnnouncementModel.fromJson(Map<String, dynamic> json) {
    return AnnouncementModel(
      id: json['id'] as String,
      tenantId: json['tenant_id'] as String,
      authorId: json['author_id'] as String,
      authorName: json['author_name'] as String? ?? '',
      title: json['title'] as String,
      body: json['body'] as String,
      attachments: (json['attachments'] as List<dynamic>?)
              ?.map((a) => AttachmentModel.fromJson(a as Map<String, dynamic>))
              .toList() ??
          [],
      priority: AnnouncementPriority.fromJson(
        json['priority'] as String? ?? 'normal',
      ),
      isPinned: json['is_pinned'] as bool? ?? false,
      readCount: json['read_count'] as int? ?? 0,
      totalRecipients: json['total_recipients'] as int? ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tenant_id': tenantId,
      'author_id': authorId,
      'author_name': authorName,
      'title': title,
      'body': body,
      'attachments': attachments.map((a) => a.toJson()).toList(),
      'priority': priority.toJson(),
      'is_pinned': isPinned,
      'read_count': readCount,
      'total_recipients': totalRecipients,
      'created_at': createdAt.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [
        id,
        tenantId,
        authorId,
        authorName,
        title,
        body,
        attachments,
        priority,
        isPinned,
        readCount,
        totalRecipients,
        createdAt,
      ];
}
