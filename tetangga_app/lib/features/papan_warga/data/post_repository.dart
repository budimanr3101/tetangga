import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tetangga_app/features/papan_warga/data/models/post_model.dart';

/// Repository for Papan Warga post CRUD operations via Supabase.
class PostRepository {
  final SupabaseClient _client;

  PostRepository(this._client);

  /// Fetch paginated timeline posts, newest first.
  ///
  /// Uses cursor-based pagination with [cursor] being the `created_at`
  /// value of the last post from the previous page.
  /// Joins with profiles to get author_name and author_unit.
  Future<List<PostModel>> getTimeline({int limit = 20, String? cursor}) async {
    var query = _client
        .from('papan_warga_posts')
        .select('*, profiles!author_id(display_name, unit_label, avatar_url)')
        .order('created_at', ascending: false)
        .limit(limit);

    if (cursor != null) {
      query = _client
          .from('papan_warga_posts')
          .select('*, profiles!author_id(display_name, unit_label, avatar_url)')
          .lt('created_at', cursor)
          .order('created_at', ascending: false)
          .limit(limit);
    }

    final response = await query;
    return (response as List<dynamic>).map((json) {
      final row = json as Map<String, dynamic>;
      // Flatten the joined profile data
      final profile = row['profiles'] as Map<String, dynamic>?;
      row['author_name'] = profile?['display_name'] ?? 'Anonim';
      row['author_unit'] = profile?['unit_label'] ?? '';
      row['author_avatar_url'] = profile?['avatar_url'];
      return PostModel.fromJson(row);
    }).toList();
  }

  /// Create a new post.
  Future<PostModel> createPost({
    required String tenantId,
    required String authorId,
    required String content,
    required List<String> images,
    String? tag,
  }) async {
    final response = await _client
        .from('papan_warga_posts')
        .insert({
          'tenant_id': tenantId,
          'author_id': authorId,
          'content': content,
          'images': images,
          'tag': tag,
        })
        .select('*, profiles!author_id(display_name, unit_label)')
        .single();

    final profile = response['profiles'] as Map<String, dynamic>?;
    response['author_name'] = profile?['display_name'] ?? 'Anonim';
    response['author_unit'] = profile?['unit_label'] ?? '';
    return PostModel.fromJson(response);
  }

  /// Delete a post by ID.
  Future<void> deletePost(String postId) async {
    await _client.from('papan_warga_posts').delete().eq('id', postId);
  }

  /// Full-text search with optional tag filter.
  ///
  /// Uses PostgreSQL full-text search via Supabase RPC.
  Future<List<PostModel>> searchPosts(String query, {String? tag}) async {
    final response = await _client.rpc('search_papan_warga_posts', params: {
      'search_query': query,
      'filter_tag': tag,
    });

    return (response as List<dynamic>)
        .map((json) => PostModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }
}
