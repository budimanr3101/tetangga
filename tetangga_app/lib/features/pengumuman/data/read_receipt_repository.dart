import 'package:supabase_flutter/supabase_flutter.dart';

/// Repository for announcement read receipt operations.
class ReadReceiptRepository {
  final SupabaseClient _client;

  ReadReceiptRepository(this._client);

  /// Mark an announcement as read by the current user (upsert).
  Future<void> markAsRead(String announcementId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    // Get tenant_id from profile
    try {
      final profile = await _client
          .from('profiles')
          .select('tenant_id')
          .eq('id', userId)
          .single();

      await _client.from('pengumuman_read_receipts').upsert(
        {
          'announcement_id': announcementId,
          'user_id': userId,
          'tenant_id': profile['tenant_id'],
          'read_at': DateTime.now().toIso8601String(),
        },
        onConflict: 'announcement_id,user_id',
      );
    } catch (_) {
      // Silently fail — read tracking is non-critical
    }
  }

  /// Get the read count for an announcement.
  Future<int> getReadCount(String announcementId) async {
    final response = await _client
        .from('pengumuman_read_receipts')
        .select()
        .eq('announcement_id', announcementId)
        .count(CountOption.exact);

    return response.count;
  }

  /// Get list of residents who have NOT read the announcement.
  Future<List<Map<String, dynamic>>> getUnreadResidents(
    String announcementId,
  ) async {
    final response = await _client.rpc(
      'get_unread_announcement_residents',
      params: {'p_announcement_id': announcementId},
    );

    return (response as List<dynamic>)
        .map((r) => r as Map<String, dynamic>)
        .toList();
  }
}
