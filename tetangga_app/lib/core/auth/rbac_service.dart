import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tetangga_app/core/auth/auth_context.dart';

/// Exception thrown when an RBAC operation fails.
class RbacException implements Exception {
  final String message;
  const RbacException(this.message);

  @override
  String toString() => 'RbacException: $message';
}

/// Role-Based Access Control service.
///
/// Provides permission and role checking against the current [AuthContext],
/// and role assignment/removal operations via Supabase. Enforces the
/// super_admin invariant: each tenant must always have at least one super_admin.
class RbacService {
  final SupabaseClient _client;
  final AuthContext _authContext;

  RbacService(this._client, this._authContext);

  /// Check if the current user has a specific permission.
  bool hasPermission(String permissionId) {
    return _authContext.hasPermission(permissionId);
  }

  /// Check if the current user has a specific role.
  bool hasRole(String role) {
    return _authContext.hasRole(role);
  }

  /// Check whether a role can be removed from a user.
  ///
  /// Returns false if removing [roleName] from [userId] would leave
  /// the tenant with zero super_admin users.
  Future<bool> canRemoveRole(
    String userId,
    String roleName,
    String tenantId,
  ) async {
    if (roleName != 'super_admin') {
      return true;
    }

    // Count how many super_admins exist in this tenant
    final response = await _client
        .from('user_roles')
        .select('id')
        .eq('tenant_id', tenantId)
        .eq('role_name', 'super_admin');

    final count = (response as List).length;

    // If this is the last super_admin, cannot remove
    if (count <= 1) {
      return false;
    }

    return true;
  }

  /// Assign a role to a user within the current tenant.
  ///
  /// Inserts a row into the `user_roles` table.
  Future<void> assignRole(String userId, String roleName) async {
    await _client.from('user_roles').insert({
      'user_id': userId,
      'tenant_id': _authContext.tenantId,
      'role_name': roleName,
    });
  }

  /// Remove a role from a user.
  ///
  /// Validates the super_admin invariant before deletion.
  /// Throws [RbacException] if removal would violate the invariant.
  Future<void> removeRole(String userId, String roleName) async {
    final canRemove = await canRemoveRole(
      userId,
      roleName,
      _authContext.tenantId,
    );

    if (!canRemove) {
      throw const RbacException(
        'Cannot remove the last super_admin from a tenant',
      );
    }

    await _client
        .from('user_roles')
        .delete()
        .eq('user_id', userId)
        .eq('tenant_id', _authContext.tenantId)
        .eq('role_name', roleName);
  }
}
