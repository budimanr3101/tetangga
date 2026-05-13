import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tetangga_app/features/papan_warga/data/models/comment_model.dart';

/// Repository for comment CRUD operations via Supabase.
class CommentRepository {
  final SupabaseClient _client;

  CommentRepository(this._client);

  /// Get all comments for a post, ordered by creation time.
  Future<List<CommentModel>> getComments(String postId) async {
    final response = await _client
        .from('papan_warga_comments')
        .select('*, profiles!author_id(display_name, unit_label, avatar_url)')
        .eq('post_id', postId)
        .order('created_at', ascending: true);

    return (response as List<dynamic>).map((json) {
      final row = json as Map<String, dynamic>;
      final profile = row['profiles'] as Map<String, dynamic>?;
      row['author_name'] = profile?['display_name'] ?? 'Anonim';
      row['author_unit'] = profile?['unit_label'] ?? '';
      row['author_avatar_url'] = profile?['avatar_url'];
      return CommentModel.fromJson(row);
    }).toList();
  }

  /// Add a comment to a post and increment the post's comment_count.
  Future<CommentModel> addComment(String postId, String content) async {
    final response = await _client
        .from('papan_warga_comments')
        .insert({
          'post_id': postId,
          'content': content,
        })
        .select()
        .single();

    // Increment comment_count on the post
    await _client.rpc('increment_comment_count', params: {
      'target_post_id': postId,
    });

    return CommentModel.fromJson(response);
  }

  /// Delete a comment and decrement the post's comment_count.
  Future<void> deleteComment(String commentId, String postId) async {
    await _client.from('papan_warga_comments').delete().eq('id', commentId);

    // Decrement comment_count on the post
    await _client.rpc('decrement_comment_count', params: {
      'target_post_id': postId,
    });
  }
}
