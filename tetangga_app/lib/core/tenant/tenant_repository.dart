import 'package:supabase_flutter/supabase_flutter.dart';

import 'tenant_config.dart';

/// Repository for loading and caching tenant configuration.
///
/// Loads [TenantConfig] from Supabase and caches in memory
/// to avoid repeated network calls during a session.
class TenantRepository {
  final SupabaseClient _client;

  /// In-memory cache keyed by tenant ID.
  final Map<String, TenantConfig> _cache = {};

  TenantRepository(this._client);

  /// Load the tenant configuration for [tenantId].
  ///
  /// Returns a cached version if available, otherwise fetches
  /// from the `tenants` table in Supabase.
  Future<TenantConfig> loadConfig(String tenantId) async {
    // Return cached config if available
    final cached = _cache[tenantId];
    if (cached != null) return cached;

    // Fetch from Supabase
    final response = await _client
        .from('tenants')
        .select()
        .eq('id', tenantId)
        .single();

    final config = TenantConfig.fromJson(response);
    _cache[tenantId] = config;
    return config;
  }

  /// Clear the cached config for a specific tenant.
  void clearCache(String tenantId) {
    _cache.remove(tenantId);
  }

  /// Clear all cached configs.
  void clearAllCache() {
    _cache.clear();
  }
}
