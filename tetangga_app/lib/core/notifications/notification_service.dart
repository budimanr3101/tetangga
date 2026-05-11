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
  }
}
