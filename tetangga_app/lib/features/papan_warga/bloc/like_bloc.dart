import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/papan_warga/data/like_repository.dart';

// --- Events ---

abstract class LikeEvent extends Equatable {
  const LikeEvent();

  @override
  List<Object?> get props => [];
}

/// Toggle like/unlike on a post. Optimistic update.
class ToggleLikeEvent extends LikeEvent {
  final String postId;
  final int currentLikeCount;
  final bool currentIsLiked;

  const ToggleLikeEvent({
    required this.postId,
    required this.currentLikeCount,
    required this.currentIsLiked,
  });

  @override
  List<Object?> get props => [postId, currentLikeCount, currentIsLiked];
}

/// Check like status for a batch of posts (e.g., when timeline loads).
class CheckLikeStatusEvent extends LikeEvent {
  final List<String> postIds;
  final Map<String, int> likeCounts;

  const CheckLikeStatusEvent({
    required this.postIds,
    required this.likeCounts,
  });

  @override
  List<Object?> get props => [postIds, likeCounts];
}

// --- State ---

class LikeState extends Equatable {
  /// Map of postId → whether the current user liked it.
  final Map<String, bool> likedPosts;

  /// Map of postId → total like count.
  final Map<String, int> likeCounts;

  const LikeState({
    this.likedPosts = const {},
    this.likeCounts = const {},
  });

  LikeState copyWith({
    Map<String, bool>? likedPosts,
    Map<String, int>? likeCounts,
  }) {
    return LikeState(
      likedPosts: likedPosts ?? this.likedPosts,
      likeCounts: likeCounts ?? this.likeCounts,
    );
  }

  bool isLiked(String postId) => likedPosts[postId] ?? false;

  int getLikeCount(String postId) => likeCounts[postId] ?? 0;

  @override
  List<Object?> get props => [likedPosts, likeCounts];
}

// --- BLoC ---

class LikeBloc extends Bloc<LikeEvent, LikeState> {
  final LikeRepository _likeRepository;

  LikeBloc({required LikeRepository likeRepository})
      : _likeRepository = likeRepository,
        super(const LikeState()) {
    on<ToggleLikeEvent>(_onToggleLike);
    on<CheckLikeStatusEvent>(_onCheckLikeStatus);
  }

  Future<void> _onToggleLike(
    ToggleLikeEvent event,
    Emitter<LikeState> emit,
  ) async {
    final postId = event.postId;
    final wasLiked = event.currentIsLiked;
    final previousCount = event.currentLikeCount;

    // Optimistic update
    final newIsLiked = !wasLiked;
    final newCount = newIsLiked ? previousCount + 1 : previousCount - 1;

    emit(state.copyWith(
      likedPosts: {...state.likedPosts, postId: newIsLiked},
      likeCounts: {...state.likeCounts, postId: newCount},
    ));

    try {
      // Perform actual toggle on backend
      await _likeRepository.toggleLike(postId);
    } catch (_) {
      // Revert on error
      emit(state.copyWith(
        likedPosts: {...state.likedPosts, postId: wasLiked},
        likeCounts: {...state.likeCounts, postId: previousCount},
      ));
    }
  }

  Future<void> _onCheckLikeStatus(
    CheckLikeStatusEvent event,
    Emitter<LikeState> emit,
  ) async {
    try {
      final statuses =
          await _likeRepository.getLikeStatuses(event.postIds);

      emit(state.copyWith(
        likedPosts: {...state.likedPosts, ...statuses},
        likeCounts: {...state.likeCounts, ...event.likeCounts},
      ));
    } catch (_) {
      // Silently fail — UI will show default (not liked, count from post)
    }
  }
}
