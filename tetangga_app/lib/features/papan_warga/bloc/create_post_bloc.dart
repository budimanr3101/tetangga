import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import 'package:tetangga_app/core/auth/auth_context.dart';
import 'package:tetangga_app/core/events/app_event.dart';
import 'package:tetangga_app/core/events/event_bus.dart';
import 'package:tetangga_app/core/offline/offline_queue.dart';
import 'package:tetangga_app/core/security/input_sanitizer.dart';
import 'package:tetangga_app/features/papan_warga/data/post_repository.dart';
import 'package:tetangga_app/features/papan_warga/domain/post_validator.dart';

// --- Events ---

abstract class CreatePostEvent extends Equatable {
  const CreatePostEvent();

  @override
  List<Object?> get props => [];
}

class SubmitPostEvent extends CreatePostEvent {
  final String content;
  final List<String> images;
  final String? tag;

  const SubmitPostEvent({
    required this.content,
    required this.images,
    this.tag,
  });

  @override
  List<Object?> get props => [content, images, tag];
}

// --- States ---

abstract class CreatePostState extends Equatable {
  const CreatePostState();

  @override
  List<Object?> get props => [];
}

class CreatePostInitial extends CreatePostState {
  const CreatePostInitial();
}

class CreatePostLoading extends CreatePostState {
  const CreatePostLoading();
}

class CreatePostSuccess extends CreatePostState {
  const CreatePostSuccess();
}

class CreatePostError extends CreatePostState {
  final String message;

  const CreatePostError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class CreatePostBloc extends Bloc<CreatePostEvent, CreatePostState> {
  final PostRepository _postRepository;
  final EventBus _eventBus;
  final OfflineQueue _offlineQueue;
  final AuthContext _authContext;
  final List<String> _validTags;
  final bool _isOnline;

  CreatePostBloc({
    required PostRepository postRepository,
    required EventBus eventBus,
    required OfflineQueue offlineQueue,
    required AuthContext authContext,
    required List<String> validTags,
    bool isOnline = true,
  })  : _postRepository = postRepository,
        _eventBus = eventBus,
        _offlineQueue = offlineQueue,
        _authContext = authContext,
        _validTags = validTags,
        _isOnline = isOnline,
        super(const CreatePostInitial()) {
    on<SubmitPostEvent>(_onSubmitPost);
  }

  Future<void> _onSubmitPost(
    SubmitPostEvent event,
    Emitter<CreatePostState> emit,
  ) async {
    emit(const CreatePostLoading());

    // Validate
    final validation = PostValidator.validate(
      content: event.content,
      images: event.images,
      tag: event.tag,
      validTags: _validTags,
    );

    if (!validation.isValid) {
      emit(CreatePostError(validation.errors.join(', ')));
      return;
    }

    // Sanitize content
    final sanitizedContent = InputSanitizer.sanitize(event.content);

    try {
      if (_isOnline) {
        // Online: insert directly
        final post = await _postRepository.createPost(
          tenantId: _authContext.tenantId,
          authorId: _authContext.userId,
          content: sanitizedContent,
          images: event.images,
          tag: event.tag,
        );

        // Publish event
        _eventBus.publish(PostCreatedEvent(
          tenantId: _authContext.tenantId,
          postId: post.id,
          authorId: _authContext.userId,
        ));
      } else {
        // Offline: queue the operation
        final operationId = const Uuid().v4();
        _offlineQueue.enqueue(QueuedOperation(
          id: operationId,
          moduleId: 'papan_warga',
          operationType: 'insert',
          table: 'papan_warga_posts',
          data: {
            'content': sanitizedContent,
            'images': event.images,
            'tag': event.tag,
          },
          createdAt: DateTime.now(),
          status: QueuedOperationStatus.pending,
        ));
      }

      emit(const CreatePostSuccess());
    } catch (e) {
      emit(CreatePostError('Gagal membuat postingan: ${e.toString()}'));
    }
  }
}
