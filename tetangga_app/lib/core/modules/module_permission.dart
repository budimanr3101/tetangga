import 'package:equatable/equatable.dart';

/// A permission that a feature module declares.
///
/// Each module defines the permissions it requires. These are matched
/// against the user's role-based permissions at runtime.
class ModulePermission extends Equatable {
  final String permissionId;
  final String displayName;
  final String description;
  final List<String> defaultRoles;

  const ModulePermission({
    required this.permissionId,
    required this.displayName,
    required this.description,
    required this.defaultRoles,
  });

  @override
  List<Object?> get props => [
        permissionId,
        displayName,
        description,
        defaultRoles,
      ];
}
