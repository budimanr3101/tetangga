import 'package:equatable/equatable.dart';

import '../auth_session.dart';
import '../check_phone_result.dart';
import '../claim_account_result.dart';

/// Base class for all authentication states.
sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

/// Initial state before any auth check.
class AuthInitial extends AuthState {
  const AuthInitial();
}

/// Loading state during auth operations.
class AuthLoading extends AuthState {
  const AuthLoading();
}

/// User is authenticated and active.
class AuthAuthenticated extends AuthState {
  final AuthSession session;

  const AuthAuthenticated(this.session);

  @override
  List<Object?> get props => [session];
}

/// User is authenticated but pending admin approval.
class AuthPending extends AuthState {
  final AuthSession session;

  const AuthPending(this.session);

  @override
  List<Object?> get props => [session];
}

/// Phone status has been determined by the check-phone function.
///
/// The UI uses [result.status] to decide the next screen:
/// - "unclaimed" / "needs_reset" → navigate to Set Password screen
/// - "active" → show password field for normal login
/// - "not_found" → show error message inline
class AuthPhoneChecked extends AuthState {
  final CheckPhoneResult result;

  const AuthPhoneChecked(this.result);

  @override
  List<Object?> get props => [result];
}

/// Account claim succeeded; the auth user and profile have been created.
///
/// The BLoC will use the returned [result.email] to perform auto sign-in,
/// transitioning to [AuthAuthenticated] on success.
class AuthClaimSuccess extends AuthState {
  final ClaimAccountResult result;

  const AuthClaimSuccess(this.result);

  @override
  List<Object?> get props => [result];
}

/// Authentication error occurred.
class AuthError extends AuthState {
  final String message;

  const AuthError(this.message);

  @override
  List<Object?> get props => [message];
}
