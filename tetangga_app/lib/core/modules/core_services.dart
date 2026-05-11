import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tetangga_app/core/auth/auth_context.dart';
import 'package:tetangga_app/core/events/event_bus.dart';
import 'package:tetangga_app/core/notifications/notification_service.dart';
import 'package:tetangga_app/core/offline/offline_queue.dart';
import 'package:tetangga_app/core/storage/storage_service.dart';
import 'package:tetangga_app/core/tenant/tenant_config.dart';

/// Bundles all platform services that are injected into feature modules.
///
/// Modules receive a [CoreServices] instance during initialization,
/// giving them access to shared infrastructure without direct coupling.
class CoreServices {
  final AuthContext authContext;
  final TenantConfig tenantConfig;
  final NotificationService notifications;
  final StorageService storage;
  final EventBus eventBus;
  final OfflineQueue offlineQueue;
  final SupabaseClient supabase;

  const CoreServices({
    required this.authContext,
    required this.tenantConfig,
    required this.notifications,
    required this.storage,
    required this.eventBus,
    required this.offlineQueue,
    required this.supabase,
  });
}
