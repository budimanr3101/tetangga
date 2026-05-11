import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/core/auth/auth_context.dart';
import 'package:tetangga_app/core/events/app_event.dart';
import 'package:tetangga_app/core/events/event_bus.dart';
import 'package:tetangga_app/core/notifications/notification_service.dart';
import 'package:tetangga_app/core/security/input_sanitizer.dart';
import 'package:tetangga_app/features/pengumuman/data/announcement_repository.dart';
import 'package:tetangga_app/features/pengumuman/data/models/announcement_model.dart';

// --- Events ---

abstract class CreateAnnouncementEvent extends Equatable {
  const CreateAnnouncementEvent();

  @override
  List<Object?> get props => [];
}

class SubmitAnnouncementEvent extends CreateAnnouncementEvent {
  final String title;
  final String body;
  final List<Map<String, dynamic>> attachments;
  final AnnouncementPriority priority;

  const SubmitAnnouncementEvent({
    required this.title,
    required this.body,
    this.attachments = const [],
    this.priority = AnnouncementPriority.normal,
  });

  @override
  List<Object?> get props => [title, body, attachments, priority];
}

// --- States ---

abstract class CreateAnnouncementState extends Equatable {
  const CreateAnnouncementState();

  @override
  List<Object?> get props => [];
}

class CreateAnnouncementInitial extends CreateAnnouncementState {
  const CreateAnnouncementInitial();
}

class CreateAnnouncementLoading extends CreateAnnouncementState {
  const CreateAnnouncementLoading();
}

class CreateAnnouncementSuccess extends CreateAnnouncementState {
  const CreateAnnouncementSuccess();
}

class CreateAnnouncementError extends CreateAnnouncementState {
  final String message;

  const CreateAnnouncementError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class CreateAnnouncementBloc
    extends Bloc<CreateAnnouncementEvent, CreateAnnouncementState> {
  final AnnouncementRepository _repository;
  final AuthContext _authContext;
  final EventBus _eventBus;
  final NotificationService _notificationService;

  CreateAnnouncementBloc({
    required AnnouncementRepository repository,
    required AuthContext authContext,
    required EventBus eventBus,
    required NotificationService notificationService,
  })  : _repository = repository,
        _authContext = authContext,
        _eventBus = eventBus,
        _notificationService = notificationService,
        super(const CreateAnnouncementInitial()) {
    on<SubmitAnnouncementEvent>(_onSubmit);
  }

  Future<void> _onSubmit(
    SubmitAnnouncementEvent event,
    Emitter<CreateAnnouncementState> emit,
  ) async {
    emit(const CreateAnnouncementLoading());

    // Authorization check: only admin/super_admin can create
    final isAuthorized = _authContext.hasRole('admin') ||
        _authContext.hasRole('super_admin');
    if (!isAuthorized) {
      emit(const CreateAnnouncementError(
        'Anda tidak memiliki izin untuk membuat pengumuman.',
      ));
      return;
    }

    try {
      // Sanitize title and body
      final sanitizedTitle = InputSanitizer.sanitize(event.title);
      final sanitizedBody = InputSanitizer.sanitize(event.body);

      // Create announcement
      final announcement = await _repository.createAnnouncement(
        title: sanitizedTitle,
        body: sanitizedBody,
        attachments: event.attachments,
        priority: event.priority,
      );

      // Broadcast notification for important/urgent announcements
      if (event.priority == AnnouncementPriority.important ||
          event.priority == AnnouncementPriority.urgent) {
        await _notificationService.broadcast(
          title: sanitizedTitle,
          body: sanitizedBody,
          notificationType: event.priority == AnnouncementPriority.urgent
              ? NotificationType.emergency
              : NotificationType.announcement,
          data: {'announcement_id': announcement.id},
        );
      }

      // Publish event
      _eventBus.publish(AnnouncementPublishedEvent(
        tenantId: _authContext.tenantId,
        announcementId: announcement.id,
        publisherId: _authContext.userId,
        priority: event.priority.toJson(),
      ));

      emit(const CreateAnnouncementSuccess());
    } catch (e) {
      emit(CreateAnnouncementError(
        'Gagal membuat pengumuman: ${e.toString()}',
      ));
    }
  }
}
