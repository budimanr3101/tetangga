import 'dart:developer' as developer;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/events/app_event.dart';
import 'package:tetangga_app/core/events/event_bus.dart';

/// Manages Supabase Realtime subscriptions for cross-device sync.
///
/// Subscribes to table changes filtered by tenant_id and publishes
/// corresponding [AppEvent]s through the [EventBus]. This enables
/// real-time updates across all connected clients in the same tenant.
class RealtimeService {
  final SupabaseClient _client;
  final EventBus _eventBus;

  RealtimeChannel? _postsChannel;
  RealtimeChannel? _announcementsChannel;
  RealtimeChannel? _paymentsChannel;
  RealtimeChannel? _tenantChannel;

  RealtimeService({
    required SupabaseClient client,
    required EventBus eventBus,
  })  : _client = client,
        _eventBus = eventBus;

  /// Subscribe to realtime changes for the given tenant.
  ///
  /// Listens to:
  /// - `papan_warga_posts` → publishes [PostCreatedEvent]
  /// - `pengumuman_announcements` → publishes [AnnouncementPublishedEvent]
  /// - `iuran_payments` → publishes [PaymentRecordedEvent]
  /// - `tenants` → publishes [TenantConfigChangedEvent]
  ///
  /// All subscriptions are filtered by [tenantId].
  void subscribe(String tenantId) {
    _subscribeToPosts(tenantId);
    _subscribeToAnnouncements(tenantId);
    _subscribeToPayments(tenantId);
    _subscribeToTenantChanges(tenantId);
  }

  void _subscribeToPosts(String tenantId) {
    _postsChannel = _client
        .channel('papan_warga_posts_$tenantId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'papan_warga_posts',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'tenant_id',
            value: tenantId,
          ),
          callback: (payload) {
            _handlePostChange(payload, tenantId);
          },
        )
        .subscribe((status, [error]) {
      developer.log(
        'Posts channel status: $status',
        name: 'RealtimeService',
        error: error,
      );
    });
  }

  void _subscribeToAnnouncements(String tenantId) {
    _announcementsChannel = _client
        .channel('pengumuman_announcements_$tenantId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'pengumuman_announcements',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'tenant_id',
            value: tenantId,
          ),
          callback: (payload) {
            _handleAnnouncementChange(payload, tenantId);
          },
        )
        .subscribe((status, [error]) {
      developer.log(
        'Announcements channel status: $status',
        name: 'RealtimeService',
        error: error,
      );
    });
  }

  void _subscribeToPayments(String tenantId) {
    _paymentsChannel = _client
        .channel('iuran_payments_$tenantId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'iuran_payments',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'tenant_id',
            value: tenantId,
          ),
          callback: (payload) {
            _handlePaymentChange(payload, tenantId);
          },
        )
        .subscribe((status, [error]) {
      developer.log(
        'Payments channel status: $status',
        name: 'RealtimeService',
        error: error,
      );
    });
  }

  void _handlePostChange(PostgresChangePayload payload, String tenantId) {
    final newRecord = payload.newRecord;
    if (newRecord.isEmpty) return;

    _eventBus.publish(PostCreatedEvent(
      tenantId: tenantId,
      postId: newRecord['id'] as String? ?? '',
      authorId: newRecord['author_id'] as String? ?? '',
    ));
  }

  void _handleAnnouncementChange(
    PostgresChangePayload payload,
    String tenantId,
  ) {
    final newRecord = payload.newRecord;
    if (newRecord.isEmpty) return;

    _eventBus.publish(AnnouncementPublishedEvent(
      tenantId: tenantId,
      announcementId: newRecord['id'] as String? ?? '',
      publisherId: newRecord['publisher_id'] as String? ?? '',
      priority: newRecord['priority'] as String? ?? 'normal',
    ));
  }

  void _handlePaymentChange(PostgresChangePayload payload, String tenantId) {
    final newRecord = payload.newRecord;
    if (newRecord.isEmpty) return;

    _eventBus.publish(PaymentRecordedEvent(
      tenantId: tenantId,
      paymentId: newRecord['id'] as String? ?? '',
      payerId: newRecord['payer_id'] as String? ?? '',
      amount: (newRecord['amount'] as num?)?.toInt() ?? 0,
    ));
  }

  void _subscribeToTenantChanges(String tenantId) {
    _tenantChannel = _client
        .channel('tenants_$tenantId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'tenants',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: tenantId,
          ),
          callback: (payload) {
            _handleTenantChange(payload, tenantId);
          },
        )
        .subscribe((status, [error]) {
      developer.log(
        'Tenant channel status: $status',
        name: 'RealtimeService',
        error: error,
      );
    });
  }

  void _handleTenantChange(PostgresChangePayload payload, String tenantId) {
    final newRecord = payload.newRecord;
    if (newRecord.isEmpty) return;

    _eventBus.publish(TenantConfigChangedEvent(tenantId: tenantId));
  }

  /// Remove all realtime subscriptions.
  void unsubscribe() {
    if (_postsChannel != null) {
      _client.removeChannel(_postsChannel!);
      _postsChannel = null;
    }
    if (_announcementsChannel != null) {
      _client.removeChannel(_announcementsChannel!);
      _announcementsChannel = null;
    }
    if (_paymentsChannel != null) {
      _client.removeChannel(_paymentsChannel!);
      _paymentsChannel = null;
    }
    if (_tenantChannel != null) {
      _client.removeChannel(_tenantChannel!);
      _tenantChannel = null;
    }
  }

  /// Dispose all subscriptions and clean up resources.
  void dispose() {
    unsubscribe();
  }
}
