import 'package:equatable/equatable.dart';

/// Base class for all authentication events.
sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

/// Login with phone number and password.
class LoginWithPhoneEvent extends AuthEvent {
  final String phone;
  final String password;

  const LoginWithPhoneEvent({
    required this.phone,
    required this.password,
  });

  @override
  List<Object?> get props => [phone, password];
}

/// Login with username and password.
class LoginWithUsernameEvent extends AuthEvent {
  final String username;
  final String password;
  final String tenantId;

  const LoginWithUsernameEvent({
    required this.username,
    required this.password,
    required this.tenantId,
  });

  @override
  List<Object?> get props => [username, password, tenantId];
}

/// Register a new account.
class RegisterEvent extends AuthEvent {
  final String phone;
  final String? username;
  final String password;
  final String tenantInviteCode;

  const RegisterEvent({
    required this.phone,
    this.username,
    required this.password,
    required this.tenantInviteCode,
  });

  @override
  List<Object?> get props => [phone, username, password, tenantInviteCode];
}

/// Log out the current user.
class LogoutEvent extends AuthEvent {
  const LogoutEvent();
}

/// Check if there's an existing session (app startup).
class CheckSessionEvent extends AuthEvent {
  const CheckSessionEvent();
}

/// Check phone number status for onboarding v2 flow.
class CheckPhoneEvent extends AuthEvent {
  final String phone;
  final String? tenantId;

  const CheckPhoneEvent({
    required this.phone,
    this.tenantId,
  });

  @override
  List<Object?> get props => [phone, tenantId];
}

/// Claim account for a pre-registered resident (set password).
class ClaimAccountEvent extends AuthEvent {
  final String phone;
  final String password;
  final String tenantId;

  const ClaimAccountEvent({
    required this.phone,
    required this.password,
    required this.tenantId,
  });

  @override
  List<Object?> get props => [phone, password, tenantId];
}
