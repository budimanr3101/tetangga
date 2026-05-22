import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException, SupabaseClient;

import '../auth_service.dart';
import '../auth_session.dart';
import '../check_phone_service.dart';
import '../claim_account_service.dart';
import 'auth_event.dart';
import 'auth_state.dart';

/// Manages authentication state for the app.
///
/// Listens to [AuthService] for session changes and emits
/// appropriate states based on the user's profile status.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthService _authService;
  final CheckPhoneService _checkPhoneService;
  final ClaimAccountService _claimAccountService;
  final SupabaseClient _supabaseClient;
  StreamSubscription<AuthSession?>? _authSubscription;

  AuthBloc({
    required AuthService authService,
    required CheckPhoneService checkPhoneService,
    required ClaimAccountService claimAccountService,
    required SupabaseClient supabaseClient,
  })  : _authService = authService,
        _checkPhoneService = checkPhoneService,
        _claimAccountService = claimAccountService,
        _supabaseClient = supabaseClient,
        super(const AuthInitial()) {
    on<CheckSessionEvent>(_onCheckSession);
    on<LoginWithPhoneEvent>(_onLoginWithPhone);
    on<LoginWithUsernameEvent>(_onLoginWithUsername);
    on<RegisterEvent>(_onRegister);
    on<LogoutEvent>(_onLogout);
    on<CheckPhoneEvent>(_onCheckPhone);
    on<ClaimAccountEvent>(_onClaimAccount);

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

  /// Checks the phone number status via the check-phone Edge Function.
  ///
  /// Emits [AuthPhoneChecked] with the result on success,
  /// or [AuthError] with an Indonesian message on failure.
  Future<void> _onCheckPhone(
    CheckPhoneEvent event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final result = await _checkPhoneService.checkPhone(
        event.phone,
        event.tenantId,
      );
      emit(AuthPhoneChecked(result));
    } on CheckPhoneException catch (e) {
      emit(AuthError(e.message));
    } catch (e) {
      emit(const AuthError('Terjadi kesalahan. Coba lagi.'));
    }
  }

  /// Claims a pre-registered account and performs auto sign-in.
  ///
  /// 1. Calls the claim-account Edge Function to create the auth user + profile.
  /// 2. On success, auto signs in with the returned email and the user's password.
  /// 3. Emits [AuthAuthenticated] with the session on success.
  /// 4. Emits [AuthError] with an Indonesian message on failure.
  Future<void> _onClaimAccount(
    ClaimAccountEvent event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final result = await _claimAccountService.claimAccount(
        event.phone,
        event.password,
        event.tenantId,
      );

      // Auto sign-in with the email returned from claim-account
      try {
        final authResponse = await _supabaseClient.auth.signInWithPassword(
          email: result.email,
          password: event.password,
        );

        if (authResponse.session == null) {
          emit(const AuthError('Gagal masuk otomatis. Coba login manual.'));
          return;
        }

        // Build a full session using AuthService
        final session = await _authService.signInWithPhone(
          result.email,
          event.password,
        );
        _emitAuthenticatedState(session, emit: emit);
      } on AuthException catch (_) {
        emit(const AuthError('Akun berhasil dibuat, tapi gagal masuk otomatis. Coba login manual.'));
      }
    } on ClaimAccountException catch (e) {
      emit(AuthError(e.message));
    } catch (e) {
      emit(const AuthError('Terjadi kesalahan. Coba lagi.'));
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
