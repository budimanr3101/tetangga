import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/core/auth/auth_context.dart';
import 'package:tetangga_app/core/events/app_event.dart';
import 'package:tetangga_app/core/events/event_bus.dart';
import 'package:tetangga_app/core/notifications/notification_service.dart';
import 'package:tetangga_app/core/security/input_sanitizer.dart';
import 'package:tetangga_app/features/papan_warga/data/comment_repository.dart';
import 'package:tetangga_app/features/papan_warga/data/models/comment_model.dart';

// --- Events ---

abstract class CommentEvent extends Equatable {
  const CommentEvent();

  @override
  List<Object?> get props => [];
}

class LoadCommentsEvent extends CommentEvent {
  final String postId;

  const LoadCommentsEvent(this.postId);

  @override
  List<Object?> get props => [postId];
}

class AddCommentEvent extends CommentEvent {
  final String postId;
  final String content;
  final String? postAuthorId;

  const AddCommentEvent({
    required this.postId,
    required this.content,
    this.postAuthorId,
  });

  @override
  List<Object?> get props => [postId, content, postAuthorId];
}

class DeleteCommentEvent extends CommentEvent {
  final String commentId;
  final String postId;
  final String commentAuthorId;

  const DeleteCommentEvent({
    required this.commentId,
    required this.postId,
    required this.commentAuthorId,
  });

  @override
  List<Object?> get props => [commentId, postId, commentAuthorId];
}

// --- States ---

abstract class CommentState extends Equatable {
  const CommentState();

  @override
  List<Object?> get props => [];
}

class CommentsInitial extends CommentState {
  const CommentsInitial();
}

class CommentsLoading extends CommentState {
  const CommentsLoading();
}

class CommentsLoaded extends CommentState {
  final List<CommentModel> comments;

  const CommentsLoaded(this.comments);

  @override
  List<Object?> get props => [comments];
}

class CommentsError extends CommentState {
  final String message;

  const CommentsError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class CommentBloc extends Bloc<CommentEvent, CommentState> {
  final CommentRepository _commentRepository;
  final EventBus _eventBus;
  final NotificationService _notificationService;
  final AuthContext _authContext;

  CommentBloc({
    required CommentRepository commentRepository,
    required EventBus eventBus,
    required NotificationService notificationService,
    required AuthContext authContext,
  })  : _commentRepository = commentRepository,
        _eventBus = eventBus,
        _notificationService = notificationService,
        _authContext = authContext,
        super(const CommentsInitial()) {
    on<LoadCommentsEvent>(_onLoadComments);
    on<AddCommentEvent>(_onAddComment);
    on<DeleteCommentEvent>(_onDeleteComment);
  }

  Future<void> _onLoadComments(
    LoadCommentsEvent event,
    Emitter<CommentState> emit,
  ) async {
    emit(const CommentsLoading());

    try {
      final comments = await _commentRepository.getComments(event.postId);
      emit(CommentsLoaded(comments));
    } catch (e) {
      emit(CommentsError('Gagal memuat komentar: ${e.toString()}'));
    }
  }

  Future<void> _onAddComment(
    AddCommentEvent event,
    Emitter<CommentState> emit,
  ) async {
    // Sanitize content
    final sanitizedContent = InputSanitizer.sanitize(event.content);

    try {
      final comment = await _commentRepository.addComment(
        event.postId,
        sanitizedContent,
      );

      // Publish event
      _eventBus.publish(CommentAddedEvent(
        tenantId: _authContext.tenantId,
        commentId: comment.id,
        parentId: event.postId,
        authorId: _authContext.userId,
      ));

      // Notify post author (if not commenting on own post)
      if (event.postAuthorId != null &&
          event.postAuthorId != _authContext.userId) {
        await _notificationService.sendToUser(
          userId: event.postAuthorId!,
          title: 'Komentar baru',
          body: '${_authContext.displayName} mengomentari postingan Anda',
          notificationType: NotificationType.comment,
          data: {'post_id': event.postId, 'comment_id': comment.id},
        );
      }

      // Reload comments
      final comments = await _commentRepository.getComments(event.postId);
      emit(CommentsLoaded(comments));
    } catch (e) {
      emit(CommentsError('Gagal menambahkan komentar: ${e.toString()}'));
    }
  }

  Future<void> _onDeleteComment(
    DeleteCommentEvent event,
    Emitter<CommentState> emit,
  ) async {
    // Authorization check: post author OR admin/super_admin
    final isPostAuthor = event.commentAuthorId == _authContext.userId;
    final isAdmin = _authContext.hasRole('admin') ||
        _authContext.hasRole('super_admin');

    if (!isPostAuthor && !isAdmin) {
      emit(const CommentsError('Anda tidak memiliki izin untuk menghapus komentar ini'));
      return;
    }

    try {
      await _commentRepository.deleteComment(event.commentId, event.postId);

      // Reload comments
      final comments = await _commentRepository.getComments(event.postId);
      emit(CommentsLoaded(comments));
    } catch (e) {
      emit(CommentsError('Gagal menghapus komentar: ${e.toString()}'));
    }
  }
}
