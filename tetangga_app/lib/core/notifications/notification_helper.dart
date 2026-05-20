import 'package:supabase_flutter/supabase_flutter.dart';

/// Helper to create in-app notifications.
///
/// Call these methods after relevant actions to notify users.
class NotificationHelper {
  static SupabaseClient get _client => Supabase.instance.client;

  /// Notify post author that someone commented on their post.
  static Future<void> notifyComment({
    required String postAuthorId,
    required String commenterName,
    required String postId,
    required String commentPreview,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == postAuthorId) return; // Don't notify self

    try {
      final profile = await _client.from('profiles').select('tenant_id').eq('id', userId!).single();
      await _client.from('notifications').insert({
        'tenant_id': profile['tenant_id'],
        'recipient_id': postAuthorId,
        'type': 'comment',
        'title': '$commenterName mengomentari postingan Anda',
        'body': commentPreview.length > 80 ? '${commentPreview.substring(0, 80)}...' : commentPreview,
        'data': {'post_id': postId},
      });
    } catch (_) {}
  }

  /// Notify post author that someone liked their post.
  static Future<void> notifyLike({
    required String postAuthorId,
    required String likerName,
    required String postId,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == postAuthorId) return;

    try {
      final profile = await _client.from('profiles').select('tenant_id').eq('id', userId!).single();
      await _client.from('notifications').insert({
        'tenant_id': profile['tenant_id'],
        'recipient_id': postAuthorId,
        'type': 'like',
        'title': '$likerName menyukai postingan Anda',
        'body': 'Tap untuk melihat postingan',
        'data': {'post_id': postId},
      });
    } catch (_) {}
  }

  /// Notify all residents about a new announcement.
  static Future<void> notifyAnnouncement({
    required String tenantId,
    required String title,
    required String priority,
    required String announcementId,
  }) async {
    try {
      final userId = _client.auth.currentUser?.id;
      // Get all residents in tenant except the author
      final residents = await _client
          .from('profiles')
          .select('id')
          .eq('tenant_id', tenantId)
          .neq('id', userId!);

      final notifications = (residents as List).map((r) => {
        'tenant_id': tenantId,
        'recipient_id': r['id'],
        'type': 'announcement',
        'title': priority == 'urgent' ? '🚨 $title' : '📢 $title',
        'body': 'Pengumuman baru dari admin',
        'data': {'announcement_id': announcementId},
      }).toList();

      if (notifications.isNotEmpty) {
        await _client.from('notifications').insert(notifications);
      }
    } catch (_) {}
  }

  /// Notify about emergency report.
  static Future<void> notifyEmergencyReport({
    required String tenantId,
    required String reporterName,
    required String category,
    required String reportId,
  }) async {
    try {
      final userId = _client.auth.currentUser?.id;
      // Notify admins and security
      final admins = await _client
          .from('user_roles')
          .select('user_id')
          .eq('tenant_id', tenantId)
          .inFilter('role_name', ['admin', 'super_admin', 'security']);

      final notifications = (admins as List)
          .where((r) => r['user_id'] != userId)
          .map((r) => {
        'tenant_id': tenantId,
        'recipient_id': r['user_id'],
        'type': 'report',
        'title': '⚠️ Laporan Darurat: $category',
        'body': '$reporterName melaporkan kejadian $category',
        'data': {'report_id': reportId},
      }).toList();

      if (notifications.isNotEmpty) {
        await _client.from('notifications').insert(notifications);
      }
    } catch (_) {}
  }

  /// Notify reporter that their report has been responded to.
  static Future<void> notifyReportResponse({
    required String reportId,
    required String reporterId,
    required String newStatus,
    required String responderName,
  }) async {
    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == reporterId) return; // Don't notify self

      final profile = await _client.from('profiles').select('tenant_id').eq('id', userId!).single();

      final title = newStatus == 'selesai'
          ? '✅ Laporan Anda telah diselesaikan'
          : '🔄 Laporan Anda sedang ditindaklanjuti';
      final body = newStatus == 'selesai'
          ? '$responderName telah menyelesaikan laporan Anda'
          : '$responderName sedang menangani laporan Anda';

      await _client.from('notifications').insert({
        'tenant_id': profile['tenant_id'],
        'recipient_id': reporterId,
        'type': 'report',
        'title': title,
        'body': body,
        'data': {'report_id': reportId},
      });
    } catch (_) {}
  }
}
