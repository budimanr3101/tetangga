import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/auth/auth_service.dart';
import 'package:tetangga_app/core/auth/auth_session.dart';
import 'package:tetangga_app/core/config/env_config.dart';
import 'package:tetangga_app/core/events/event_bus.dart';
import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/modules/module_registry.dart';
import 'package:tetangga_app/core/notifications/notification_service.dart';
import 'package:tetangga_app/core/offline/connectivity_monitor.dart';
import 'package:tetangga_app/core/offline/offline_queue.dart';
import 'package:tetangga_app/core/storage/storage_service.dart';
import 'package:tetangga_app/core/tenant/tenant_config.dart';
import 'package:tetangga_app/core/tenant/tenant_repository.dart';
import 'package:tetangga_app/features/iuran/iuran_module.dart';
import 'package:tetangga_app/features/lainnya/lainnya_module.dart';
import 'package:tetangga_app/features/laporan_darurat/laporan_darurat_module.dart';
import 'package:tetangga_app/features/marketplace/marketplace_module.dart';
import 'package:tetangga_app/features/papan_warga/papan_warga_module.dart';
import 'package:tetangga_app/features/pengumuman/pengumuman_module.dart';

/// Handles the app startup sequence.
///
/// Responsible for:
/// 1. Initializing Supabase
/// 2. Checking existing sessions
/// 3. Building core services from an authenticated session
/// 4. Creating and populating the module registry
class AppInitializer {
  SupabaseClient? _supabaseClient;
  AuthService? _authService;

  /// Initialize Supabase and check for an existing session.
  ///
  /// Returns the current [AuthSession] if the user is already
  /// logged in, or `null` if no session exists.
  Future<AuthSession?> initialize() async {
    await Supabase.initialize(
      url: EnvConfig.supabaseUrl,
      anonKey: EnvConfig.supabaseAnonKey,
    );

    _supabaseClient = Supabase.instance.client;
    _authService = SupabaseAuthService(_supabaseClient!);

    return _authService!.getCurrentSession();
  }

  /// The Supabase client instance after initialization.
  SupabaseClient get supabaseClient {
    assert(_supabaseClient != null, 'Call initialize() first');
    return _supabaseClient!;
  }

  /// The auth service instance after initialization.
  AuthService get authService {
    assert(_authService != null, 'Call initialize() first');
    return _authService!;
  }

  /// Build all core services from an authenticated session.
  ///
  /// Loads the tenant config and creates service instances
  /// scoped to the user's tenant.
  Future<CoreServices> buildCoreServices(AuthSession session) async {
    final client = supabaseClient;
    final tenantId = session.authContext.tenantId;

    // Load tenant configuration
    final tenantRepository = TenantRepository(client);
    final tenantConfig = await tenantRepository.loadConfig(tenantId);

    // Create core service instances
    final eventBus = StreamEventBus();
    final notificationService = SupabaseNotificationService(
      client,
      tenantId: tenantId,
    );
    final storageService = SupabaseStorageService(client);
    final offlineQueue = InMemoryOfflineQueue();
    final connectivityMonitor = ConnectivityMonitor();
    connectivityMonitor.start();

    return CoreServices(
      authContext: session.authContext,
      tenantConfig: tenantConfig,
      notifications: notificationService,
      storage: storageService,
      eventBus: eventBus,
      offlineQueue: offlineQueue,
      supabase: client,
    );
  }

  /// Load tenant config for the given session.
  Future<TenantConfig> loadTenantConfig(AuthSession session) async {
    final tenantRepository = TenantRepository(supabaseClient);
    return tenantRepository.loadConfig(session.authContext.tenantId);
  }

  /// Build the module registry with all available feature modules.
  ModuleRegistry buildModuleRegistry() {
    return ModuleRegistry([
      PapanWargaModule(),
      MarketplaceModule(),
      IuranModule(),
      PengumumanModule(),
      LaporanDaruratModule(),
      LainnyaModule(),
    ]);
  }
}
