import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/features/pengumuman/data/models/announcement_model.dart';

/// Repository for announcement CRUD operations via Supabase.
class AnnouncementRepository {
  final SupabaseClient _client;

  AnnouncementRepository(this._client);

  /// Fetch announcements ordered by pinned first, then by created_at DESC.
  Future<List<AnnouncementModel>> getAnnouncements({int limit = 20}) async {
    final response = await _client
        .from('pengumuman_announcements')
        .select()
        .order('is_pinned', ascending: false)
        .order('created_at', ascending: false)
        .limit(limit);

    return (response as List<dynamic>)
        .map((json) =>
            AnnouncementModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Create a new announcement.
  Future<AnnouncementModel> createAnnouncement({
    required String title,
    required String body,
    required List<Map<String, dynamic>> attachments,
    required AnnouncementPriority priority,
  }) async {
    final userId = _client.auth.currentUser!.id;
    final profile = await _client
        .from('profiles')
        .select('tenant_id')
        .eq('id', userId)
        .single();

    final response = await _client
        .from('pengumuman_announcements')
        .insert({
          'tenant_id': profile['tenant_id'],
          'author_id': userId,
          'title': title,
          'body': body,
          'attachments': attachments,
          'priority': priority.toJson(),
        })
        .select()
        .single();

    return AnnouncementModel.fromJson(response);
  }

  /// Pin an announcement.
  Future<void> pinAnnouncement(String id) async {
    await _client
        .from('pengumuman_announcements')
        .update({'is_pinned': true})
        .eq('id', id);
  }

  /// Unpin an announcement.
  Future<void> unpinAnnouncement(String id) async {
    await _client
        .from('pengumuman_announcements')
        .update({'is_pinned': false})
        .eq('id', id);
  }

  /// Delete an announcement.
  Future<void> deleteAnnouncement(String id) async {
    await _client.from('pengumuman_announcements').delete().eq('id', id);
  }

  /// Mark an announcement as read by the current user (upsert).
  Future<void> markAsRead(String announcementId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    final profile = await _client
        .from('profiles')
        .select('tenant_id')
        .eq('id', userId)
        .single();

    await _client.from('pengumuman_read_receipts').upsert({
      'tenant_id': profile['tenant_id'],
      'announcement_id': announcementId,
      'user_id': userId,
    }, onConflict: 'announcement_id,user_id');
  }

  /// Get IDs of announcements the current user has NOT read.
  Future<List<String>> getUnreadIds(List<String> announcementIds) async {
    if (announcementIds.isEmpty) return [];

    final userId = _client.auth.currentUser?.id;
    if (userId == null) return announcementIds;

    final response = await _client
        .from('pengumuman_read_receipts')
        .select('announcement_id')
        .eq('user_id', userId)
        .inFilter('announcement_id', announcementIds);

    final readIds = (response as List<dynamic>)
        .map((r) => r['announcement_id'] as String)
        .toSet();

    return announcementIds.where((id) => !readIds.contains(id)).toList();
  }
}
