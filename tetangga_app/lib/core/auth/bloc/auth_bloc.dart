import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../auth_service.dart';
import '../auth_session.dart';
import 'auth_event.dart';
import 'auth_state.dart';

/// Manages authentication state for the app.
///
/// Listens to [AuthService] for session changes and emits
/// appropriate states based on the user's profile status.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthService _authService;
  StreamSubscription<AuthSession?>? _authSubscription;

  AuthBloc({required AuthService authService})
      : _authService = authService,
        super(const AuthInitial()) {
    on<CheckSessionEvent>(_onCheckSession);
    on<LoginWithPhoneEvent>(_onLoginWithPhone);
    on<LoginWithUsernameEvent>(_onLoginWithUsername);
    on<RegisterEvent>(_onRegister);
    on<LogoutEvent>(_onLogout);

    // Listen to auth state changes from the service
    _authSubscription = _authService.authStateChanges.listen(
      (session) {
        if (session != null) {
          _emitAuthenticatedState(session);
        }
      },
    );
  }

  Future<void> _onCheckSession(
    CheckSessionEvent event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final session = await _authService.getCurrentSession();
      if (session == null) {
        emit(const AuthInitial());
      } else {
        _emitAuthenticatedState(session, emit: emit);
      }
    } on AuthException catch (e) {
      emit(AuthError(e.message));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onLoginWithPhone(
    LoginWithPhoneEvent event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final session = await _authService.signInWithPhone(
        event.phone,
        event.password,
      );
      _emitAuthenticatedState(session, emit: emit);
    } on AuthException catch (e) {
      emit(AuthError(e.message));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onLoginWithUsername(
    LoginWithUsernameEvent event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final session = await _authService.signInWithUsername(
        event.username,
        event.password,
        tenantId: event.tenantId,
      );
      _emitAuthenticatedState(session, emit: emit);
    } on AuthException catch (e) {
      emit(AuthError(e.message));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onRegister(
    RegisterEvent event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final session = await _authService.signUp(
        phone: event.phone,
        username: event.username,
        password: event.password,
        tenantInviteCode: event.tenantInviteCode,
      );
      _emitAuthenticatedState(session, emit: emit);
    } on AuthException catch (e) {
      emit(AuthError(e.message));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onLogout(
    LogoutEvent event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      await _authService.signOut();
      emit(const AuthInitial());
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  /// Emit [AuthAuthenticated] or [AuthPending] based on profile status.
  void _emitAuthenticatedState(AuthSession session, {Emitter<AuthState>? emit}) {
    // Check if user has the 'pending' status by looking at roles/context
    // A pending user won't have meaningful roles yet, but we check via
    // the auth context which is built from the profile.
    // The profile status is reflected in whether the user has active roles.
    // For a more direct check, we look at the session's auth context.
    // If the user's unit is empty, they're likely still in onboarding.
    final isPending = session.authContext.unit.isEmpty;

    if (isPending) {
      if (emit != null) {
        emit(AuthPending(session));
      }
    } else {
      if (emit != null) {
        emit(AuthAuthenticated(session));
      }
    }
  }

  @override
  Future<void> close() {
    _authSubscription?.cancel();
    return super.close();
  }
}
