import 'package:equatable/equatable.dart';

import 'auth_context.dart';

/// Wraps a Supabase session with app-specific auth context.
///
/// Contains the raw tokens for API calls plus the resolved
/// [AuthContext] with tenant, roles, and permissions.
class AuthSession extends Equatable {
  final String accessToken;
  final String refreshToken;
  final String userId;
  final AuthContext authContext;

  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.authContext,
  });

  @override
  List<Object?> get props => [accessToken, refreshToken, userId, authContext];
}
