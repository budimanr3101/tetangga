import 'package:supabase_flutter/supabase_flutter.dart';

/// Service for checking platform-level super admin status.
///
/// Platform admins are stored in the `platform_admins` table and have
/// cross-tenant privileges (e.g., creating/managing tenants).
/// This is distinct from tenant-level super_admin roles.
class PlatformAdminService {
  final SupabaseClient _client;

  /// Cached result of the platform admin check for the current user.
  bool? _cachedIsPlatformAdmin;

  /// The user ID for which the cached result applies.
  String? _cachedUserId;

  PlatformAdminService(this._client);

  /// Check if a specific user is a platform admin.
  ///
  /// Queries the `platform_admins` table directly.
  /// Returns `true` if the user has a record in the table.
  Future<bool> isPlatformAdmin(String userId) async {
    final response = await _client
        .from('platform_admins')
        .select('user_id')
        .eq('user_id', userId)
        .maybeSingle();

    return response != null;
  }

  /// Check if the currently authenticated user is a platform admin.
  ///
  /// Caches the result after the first check to avoid repeated queries.
  /// Returns `false` if no user is authenticated.
  Future<bool> isPlatformAdminCached() async {
    final currentUser = _client.auth.currentUser;
    if (currentUser == null) return false;

    final userId = currentUser.id;

    // Return cached result if it's for the same user
    if (_cachedUserId == userId && _cachedIsPlatformAdmin != null) {
      return _cachedIsPlatformAdmin!;
    }

    final result = await isPlatformAdmin(userId);
    _cachedUserId = userId;
    _cachedIsPlatformAdmin = result;
    return result;
  }

  /// Clear the cached platform admin status.
  ///
  /// Call this on sign-out or when the user changes.
  void clearCache() {
    _cachedIsPlatformAdmin = null;
    _cachedUserId = null;
  }
}
