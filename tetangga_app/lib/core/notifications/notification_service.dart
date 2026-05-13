import 'package:supabase_flutter/supabase_flutter.dart';

/// Types of notifications the app can send.
enum NotificationType {
  announcement,
  payment,
  comment,
  post,
  emergency,
  general,
}

/// Abstract interface for sending push notifications.
///
/// The actual FCM dispatch happens server-side via a Supabase Edge Function.
/// The client triggers the notification by calling the edge function with
/// the appropriate scope and recipients.
abstract class NotificationService {
  /// Send a notification to a specific user.
  Future<NotificationResult> sendToUser({
    required String userId,
    required String title,
    required String body,
    required NotificationType notificationType,
    Map<String, dynamic> data,
  });

  /// Send a notification to all users with a specific role.
  Future<NotificationResult> sendToRole({
    required String role,
    required String title,
    required String body,
    required NotificationType notificationType,
    Map<String, dynamic> data,
  });

  /// Broadcast a notification to all users in the tenant.
  Future<NotificationResult> broadcast({
    required String title,
    required String body,
    required NotificationType notificationType,
    Map<String, dynamic> data,
  });
}

/// Result of a notification send operation.
class NotificationResult {
  final int sent;
  final int failed;

  const NotificationResult({required this.sent, required this.failed});

  factory NotificationResult.fromJson(Map<String, dynamic> json) {
    return NotificationResult(
      sent: json['sent'] as int? ?? 0,
      failed: json['failed'] as int? ?? 0,
    );
  }
}

/// Supabase-backed implementation of [NotificationService].
///
/// Calls the `send-notification` Edge Function which handles:
/// - Recipient resolution (by user, role, or broadcast)
/// - Notification preference checking
/// - FCM dispatch
/// - Invalid token cleanup
class SupabaseNotificationService implements NotificationService {
  final SupabaseClient _client;
  final String _tenantId;

  SupabaseNotificationService(this._client, {required String tenantId})
      : _tenantId = tenantId;

  @override
  Future<NotificationResult> sendToUser({
    required String userId,
    required String title,
    required String body,
    required NotificationType notificationType,
    Map<String, dynamic> data = const {},
  }) async {
    return _send(
      scope: 'user',
      recipients: [userId],
      title: title,
      body: body,
      notificationType: notificationType,
      data: data,
    );
  }

  @override
  Future<NotificationResult> sendToRole({
    required String role,
    required String title,
    required String body,
    required NotificationType notificationType,
    Map<String, dynamic> data = const {},
  }) async {
    return _send(
      scope: 'role',
      recipients: [role],
      title: title,
      body: body,
      notificationType: notificationType,
      data: data,
    );
  }

  @override
  Future<NotificationResult> broadcast({
    required String title,
    required String body,
    required NotificationType notificationType,
    Map<String, dynamic> data = const {},
  }) async {
    return _send(
      scope: 'broadcast',
      recipients: [],
      title: title,
      body: body,
      notificationType: notificationType,
      data: data,
    );
  }

  Future<NotificationResult> _send({
    required String scope,
    required List<String> recipients,
    required String title,
    required String body,
    required NotificationType notificationType,
    required Map<String, dynamic> data,
  }) async {
    // 1. Insert in-app notification to database (for notification center)
    if (scope == 'user' && recipients.isNotEmpty) {
      for (final recipientId in recipients) {
        try {
          await _client.from('notifications').insert({
            'tenant_id': _tenantId,
            'recipient_id': recipientId,
            'type': notificationType.name,
            'title': title,
            'body': body,
            'data': data,
            'is_read': false,
          });
        } catch (_) {
          // Best-effort: don't fail if in-app notification insert fails
        }
      }
    } else if (scope == 'role' && recipients.isNotEmpty) {
      // Get all users with this role and insert notification for each
      try {
        final roleUsers = await _client
            .from('user_roles')
            .select('user_id')
            .eq('tenant_id', _tenantId)
            .eq('role_name', recipients.first);
        for (final row in roleUsers as List) {
          await _client.from('notifications').insert({
            'tenant_id': _tenantId,
            'recipient_id': row['user_id'],
            'type': notificationType.name,
            'title': title,
            'body': body,
            'data': data,
            'is_read': false,
          });
        }
      } catch (_) {}
    } else if (scope == 'broadcast') {
      // Get all active profiles in tenant and insert notification for each
      try {
        final profiles = await _client
            .from('profiles')
            .select('id')
            .eq('tenant_id', _tenantId)
            .eq('status', 'active');
        for (final row in profiles as List) {
          await _client.from('notifications').insert({
            'tenant_id': _tenantId,
            'recipient_id': row['id'],
            'type': notificationType.name,
            'title': title,
            'body': body,
            'data': data,
            'is_read': false,
          });
        }
      } catch (_) {}
    }

    // 2. Call edge function for push notification (FCM)
    try {
      final response = await _client.functions.invoke(
        'send-notification',
        body: {
          'tenant_id': _tenantId,
          'scope': scope,
          'recipients': recipients,
          'title': title,
          'body': body,
          'notification_type': notificationType.name,
          'data': data,
        },
      );

      final responseData = response.data as Map<String, dynamic>?;
      if (responseData == null) {
        return const NotificationResult(sent: 0, failed: 0);
      }

      return NotificationResult.fromJson(responseData);
    } catch (_) {
      // Edge function might not be deployed — in-app notification still works
      return const NotificationResult(sent: 0, failed: 0);
    }
  }
}
