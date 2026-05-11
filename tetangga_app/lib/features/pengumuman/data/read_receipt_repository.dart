import 'package:supabase_flutter/supabase_flutter.dart';

/// Repository for announcement read receipt operations.
class ReadReceiptRepository {
  final SupabaseClient _client;

  ReadReceiptRepository(this._client);

  /// Mark an announcement as read by the current user (upsert).
  Future<void> markAsRead(String announcementId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    await _client.from('announcement_read_receipts').upsert({
      'announcement_id': announcementId,
      'user_id': userId,
    });
  }

  /// Get the read count for an announcement.
  Future<int> getReadCount(String announcementId) async {
    final response = await _client
        .from('announcement_read_receipts')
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
