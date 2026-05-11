import 'package:equatable/equatable.dart';

/// Authenticated user context containing tenant association and permissions.
///
/// Built from the user's profile + role assignments after successful login.
class AuthContext extends Equatable {
  final String userId;
  final String tenantId;
  final String displayName;
  final String unit;
  final List<String> roles;
  final Map<String, bool> permissions;

  const AuthContext({
    required this.userId,
    required this.tenantId,
    required this.displayName,
    required this.unit,
    required this.roles,
    required this.permissions,
  });

  /// Check if the user has a specific permission.
  bool hasPermission(String permissionId) => permissions[permissionId] ?? false;

  /// Check if the user has a specific role.
  bool hasRole(String role) => roles.contains(role);

  /// Build an [AuthContext] from a profile map and a list of role definitions.
  ///
  /// [profile] is expected to match the `profiles` table columns.
  /// [roleNames] is the list of role names from user_roles table.
  /// [roleDefinitions] is a list of role_definitions rows for the user's roles.
  factory AuthContext.fromProfile({
    required Map<String, dynamic> profile,
    required List<String> roleNames,
    required List<Map<String, dynamic>> roleDefinitions,
  }) {
    // Merge permissions from all role definitions
    final permissions = <String, bool>{};
    for (final roleDef in roleDefinitions) {
      final perms = roleDef['permissions'];
      if (perms is List) {
        for (final p in perms) {
          permissions[p as String] = true;
        }
      }
    }

    return AuthContext(
      userId: profile['id'] as String,
      tenantId: profile['tenant_id'] as String,
      displayName: profile['display_name'] as String,
      unit: profile['unit_label'] as String,
      roles: roleNames,
      permissions: permissions,
    );
  }

  @override
  List<Object?> get props => [
        userId,
        tenantId,
        displayName,
        unit,
        roles,
        permissions,
      ];
}
