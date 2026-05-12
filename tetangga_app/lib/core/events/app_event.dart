import 'package:equatable/equatable.dart';

/// Base class for all application events published through the [EventBus].
///
/// Events enable loose coupling between feature modules.
/// Modules publish events when significant actions occur, and other
/// modules can subscribe without direct dependencies.
abstract class AppEvent extends Equatable {
  /// The type identifier for this event (e.g., 'post_created').
  String get eventType;

  /// The module that originated this event.
  String get sourceModule;

  /// The tenant context for this event.
  final String tenantId;

  /// When this event was created.
  final DateTime timestamp;

  /// Additional event-specific data.
  final Map<String, dynamic> payload;

  AppEvent({
    required this.tenantId,
    DateTime? timestamp,
    this.payload = const {},
  }) : timestamp = timestamp ?? DateTime.now();

  @override
  List<Object?> get props => [eventType, sourceModule, tenantId, timestamp, payload];
}

/// Published when a new post is created in Papan Warga.
class PostCreatedEvent extends AppEvent {
  @override
  String get eventType => 'post_created';

  @override
  String get sourceModule => 'papan_warga';

  final String postId;
  final String authorId;

  PostCreatedEvent({
    required super.tenantId,
    required this.postId,
    required this.authorId,
    super.timestamp,
    super.payload,
  });

  @override
  List<Object?> get props => [...super.props, postId, authorId];
}

/// Published when an official announcement is published.
class AnnouncementPublishedEvent extends AppEvent {
  @override
  String get eventType => 'announcement_published';

  @override
  String get sourceModule => 'pengumuman_resmi';

  final String announcementId;
  final String publisherId;
  final String priority;

  AnnouncementPublishedEvent({
    required super.tenantId,
    required this.announcementId,
    required this.publisherId,
    this.priority = 'normal',
    super.timestamp,
    super.payload,
  });

  @override
  List<Object?> get props =>
      [...super.props, announcementId, publisherId, priority];
}

/// Published when a payment is recorded in the Iuran module.
class PaymentRecordedEvent extends AppEvent {
  @override
  String get eventType => 'payment_recorded';

  @override
  String get sourceModule => 'iuran';

  final String paymentId;
  final String payerId;
  final int amount;

  PaymentRecordedEvent({
    required super.tenantId,
    required this.paymentId,
    required this.payerId,
    required this.amount,
    super.timestamp,
    super.payload,
  });

  @override
  List<Object?> get props => [...super.props, paymentId, payerId, amount];
}

/// Published when a comment is added to a post or announcement.
class CommentAddedEvent extends AppEvent {
  @override
  String get eventType => 'comment_added';

  @override
  String get sourceModule => 'papan_warga';

  final String commentId;
  final String parentId;
  final String authorId;

  CommentAddedEvent({
    required super.tenantId,
    required this.commentId,
    required this.parentId,
    required this.authorId,
    super.timestamp,
    super.payload,
  });

  @override
  List<Object?> get props => [...super.props, commentId, parentId, authorId];
}

/// Published when the tenant configuration is updated (e.g., name, branding, settings).
/// Mobile app should reload tenant config when this event is received.
class TenantConfigChangedEvent extends AppEvent {
  @override
  String get eventType => 'tenant_config_changed';

  @override
  String get sourceModule => 'core_platform';

  TenantConfigChangedEvent({
    required super.tenantId,
    super.timestamp,
    super.payload,
  });
}
