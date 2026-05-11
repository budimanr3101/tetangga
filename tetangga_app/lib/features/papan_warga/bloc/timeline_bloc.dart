import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/papan_warga/data/models/post_model.dart';
import 'package:tetangga_app/features/papan_warga/data/post_repository.dart';

// --- Events ---

abstract class TimelineEvent extends Equatable {
  const TimelineEvent();

  @override
  List<Object?> get props => [];
}

class LoadTimelineEvent extends TimelineEvent {
  const LoadTimelineEvent();
}

class LoadMoreEvent extends TimelineEvent {
  const LoadMoreEvent();
}

class RefreshTimelineEvent extends TimelineEvent {
  const RefreshTimelineEvent();
}

// --- States ---

abstract class TimelineState extends Equatable {
  const TimelineState();

  @override
  List<Object?> get props => [];
}

class TimelineInitial extends TimelineState {
  const TimelineInitial();
}

class TimelineLoading extends TimelineState {
  const TimelineLoading();
}

class TimelineLoaded extends TimelineState {
  final List<PostModel> posts;
  final bool hasMore;
  final String? cursor;

  const TimelineLoaded({
    required this.posts,
    required this.hasMore,
    this.cursor,
  });

  @override
  List<Object?> get props => [posts, hasMore, cursor];
}

class TimelineError extends TimelineState {
  final String message;

  const TimelineError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class TimelineBloc extends Bloc<TimelineEvent, TimelineState> {
  final PostRepository _postRepository;
  static const int _pageSize = 20;

  TimelineBloc({required PostRepository postRepository})
      : _postRepository = postRepository,
        super(const TimelineInitial()) {
    on<LoadTimelineEvent>(_onLoadTimeline);
    on<LoadMoreEvent>(_onLoadMore);
    on<RefreshTimelineEvent>(_onRefresh);
  }

  Future<void> _onLoadTimeline(
    LoadTimelineEvent event,
    Emitter<TimelineState> emit,
  ) async {
    emit(const TimelineLoading());

    try {
      final posts = await _postRepository.getTimeline(limit: _pageSize);
      final hasMore = posts.length >= _pageSize;
      final cursor =
          posts.isNotEmpty ? posts.last.createdAt.toIso8601String() : null;

      emit(TimelineLoaded(posts: posts, hasMore: hasMore, cursor: cursor));
    } catch (e) {
      emit(TimelineError('Gagal memuat timeline: ${e.toString()}'));
    }
  }

  Future<void> _onLoadMore(
    LoadMoreEvent event,
    Emitter<TimelineState> emit,
  ) async {
    final currentState = state;
    if (currentState is! TimelineLoaded || !currentState.hasMore) return;

    try {
      final newPosts = await _postRepository.getTimeline(
        limit: _pageSize,
        cursor: currentState.cursor,
      );

      final allPosts = [...currentState.posts, ...newPosts];
      final hasMore = newPosts.length >= _pageSize;
      final cursor =
          newPosts.isNotEmpty ? newPosts.last.createdAt.toIso8601String() : null;

      emit(TimelineLoaded(posts: allPosts, hasMore: hasMore, cursor: cursor));
    } catch (e) {
      // Keep existing posts on load-more failure
      emit(TimelineLoaded(
        posts: currentState.posts,
        hasMore: currentState.hasMore,
        cursor: currentState.cursor,
      ));
    }
  }

  Future<void> _onRefresh(
    RefreshTimelineEvent event,
    Emitter<TimelineState> emit,
  ) async {
    try {
      final posts = await _postRepository.getTimeline(limit: _pageSize);
      final hasMore = posts.length >= _pageSize;
      final cursor =
          posts.isNotEmpty ? posts.last.createdAt.toIso8601String() : null;

      emit(TimelineLoaded(posts: posts, hasMore: hasMore, cursor: cursor));
    } catch (e) {
      emit(TimelineError('Gagal memuat timeline: ${e.toString()}'));
    }
  }
}
