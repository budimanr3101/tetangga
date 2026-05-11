import 'package:supabase_flutter/supabase_flutter.dart';

/// Repository for managing post likes (upvotes) via Supabase.
class LikeRepository {
  final SupabaseClient _client;

  LikeRepository(this._client);

  String get _userId => _client.auth.currentUser!.id;

  /// Toggle like on a post.
  ///
  /// If the user already liked the post, removes the like and decrements count.
  /// If not liked, adds a like and increments count.
  ///
  /// Returns `true` if the post is now liked, `false` if unliked.
  Future<bool> toggleLike(String postId) async {
    final isCurrentlyLiked = await isLiked(postId);

    if (isCurrentlyLiked) {
      // Unlike: delete the like row
      await _client
          .from('papan_warga_likes')
          .delete()
          .eq('post_id', postId)
          .eq('user_id', _userId);

      // Decrement like_count
      await _client.rpc('decrement_like_count', params: {'p_post_id': postId});

      return false;
    } else {
      // Get tenant_id from user profile
      final profile = await _client
          .from('profiles')
          .select('tenant_id')
          .eq('id', _userId)
          .single();

      // Like: insert a new like row
      await _client.from('papan_warga_likes').insert({
        'tenant_id': profile['tenant_id'],
        'post_id': postId,
        'user_id': _userId,
      });

      // Increment like_count
      await _client.rpc('increment_like_count', params: {'p_post_id': postId});

      return true;
    }
  }

  /// Check if the current user has liked a specific post.
  Future<bool> isLiked(String postId) async {
    final response = await _client
        .from('papan_warga_likes')
        .select('id')
        .eq('post_id', postId)
        .eq('user_id', _userId)
        .maybeSingle();

    return response != null;
  }

  /// Get the like count for a specific post.
  Future<int> getLikeCount(String postId) async {
    final response = await _client
        .from('papan_warga_posts')
        .select('like_count')
        .eq('id', postId)
        .single();

    return response['like_count'] as int? ?? 0;
  }

  /// Check like status for multiple posts at once (batch).
  ///
  /// Returns a map of postId → isLiked.
  Future<Map<String, bool>> getLikeStatuses(List<String> postIds) async {
    if (postIds.isEmpty) return {};

    final response = await _client
        .from('papan_warga_likes')
        .select('post_id')
        .eq('user_id', _userId)
        .inFilter('post_id', postIds);

    final likedPostIds =
        (response as List<dynamic>).map((r) => r['post_id'] as String).toSet();

    return {
      for (final postId in postIds) postId: likedPostIds.contains(postId),
    };
  }
}
