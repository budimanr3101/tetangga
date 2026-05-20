import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_context.dart';
import 'auth_session.dart';

/// Abstract authentication service interface.
///
/// Supports two credential-based login methods:
/// - Phone number + password
/// - Username + password
///
/// No OTP is used. Phone and username are mapped to email format
/// for Supabase Auth compatibility.
abstract class AuthService {
  /// Sign in with phone number and password.
  ///
  /// Phone is mapped to `{phone}@tetangga.app` for Supabase Auth.
  /// If the input looks like an email (contains @), it's used directly.
  Future<AuthSession> signInWithPhone(String phone, String password);

  /// Sign in with username and password.
  ///
  /// Username is mapped to `{username}@{tenantId}.tetangga.app`.
  /// Requires [tenantId] to scope the username.
  Future<AuthSession> signInWithUsername(
    String username,
    String password, {
    required String tenantId,
  });

  /// Register a new account.
  ///
  /// Creates a Supabase Auth user and a profile entry.
  /// The user starts in 'pending' status until admin approval.
  Future<AuthSession> signUp({
    required String phone,
    String? username,
    required String password,
    required String tenantInviteCode,
  });

  /// Sign out the current user.
  Future<void> signOut();

  /// Get the current session if one exists.
  Future<AuthSession?> getCurrentSession();

  /// Stream of auth state changes.
  Stream<AuthSession?> get authStateChanges;
}

/// Supabase-backed implementation of [AuthService].
///
/// Maps phone/username to email format since Supabase Auth
/// uses email/password under the hood.
class SupabaseAuthService implements AuthService {
  final SupabaseClient _client;

  SupabaseAuthService(this._client);

  /// Email format for phone-based login.
  static String phoneToEmail(String phone) {
    // Normalize: remove spaces, dashes, leading +
    final normalized = phone.replaceAll(RegExp(r'[\s\-\+]'), '');
    return '$normalized@tetangga.app';
  }

  /// Email format for username-based login.
  static String usernameToEmail(String username, String tenantId) {
    return '$username@$tenantId.tetangga.app';
  }

  @override
  Future<AuthSession> signInWithPhone(String phone, String password) async {
    // If input looks like an email, use it directly
    final email = phone.contains('@') ? phone : phoneToEmail(phone);
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );

    final userId = response.user!.id;

    // Load profile, roles in PARALLEL
    final profile = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .single();

    final userRoles = await _client
        .from('user_roles')
        .select('role_name')
        .eq('user_id', userId);

    final tenantId = profile['tenant_id'] as String;
    final roleNames = (userRoles as List).map((r) => (r as Map<String, dynamic>)['role_name'] as String).toList();

    // Update claims in background (don't await — best effort)
    _updateClaims(userId, tenantId);

    // Load role definitions (only if roles exist)
    List<Map<String, dynamic>> roleDefinitions = [];
    if (roleNames.isNotEmpty) {
      final defs = await _client
          .from('role_definitions')
          .select()
          .eq('tenant_id', tenantId)
          .inFilter('role_name', roleNames);
      roleDefinitions = List<Map<String, dynamic>>.from(defs);
    }

    final authContext = AuthContext.fromProfile(
      profile: profile,
      roleNames: roleNames,
      roleDefinitions: roleDefinitions,
    );

    return AuthSession(
      accessToken: response.session!.accessToken,
      refreshToken: response.session!.refreshToken ?? '',
      userId: userId,
      authContext: authContext,
    );
  }

  @override
  Future<AuthSession> signInWithUsername(
    String username,
    String password, {
    required String tenantId,
  }) async {
    final email = usernameToEmail(username, tenantId);
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );

    // Update JWT claims with tenant_id and roles
    final userId = response.user!.id;
    await _updateClaims(userId, tenantId);

    // Refresh session to get new JWT with updated claims
    await _client.auth.refreshSession();

    return _buildSession(_client.auth.currentSession!);
  }

  @override
  Future<AuthSession> signUp({
    required String phone,
    String? username,
    required String password,
    required String tenantInviteCode,
  }) async {
    // 1. Validate invite code and get tenant
    final tenantResponse = await _client
        .from('tenants')
        .select('id')
        .eq('invite_code', tenantInviteCode)
        .maybeSingle();

    if (tenantResponse == null) {
      throw AuthException('Invalid invite code');
    }

    final tenantId = tenantResponse['id'] as String;

    // 2. Create Supabase Auth user with phone-based email
    final email = phoneToEmail(phone);
    final response = await _client.auth.signUp(
      email: email,
      password: password,
      data: {
        'phone': phone,
        'username': username,
        'tenant_id': tenantId,
      },
    );

    if (response.session == null) {
      throw AuthException('Sign up failed: no session returned');
    }

    final userId = response.user!.id;

    // 3. Create profile with pending status
    await _client.from('profiles').insert({
      'id': userId,
      'tenant_id': tenantId,
      'display_name': username ?? phone,
      'phone': phone,
      'username': username,
      'unit_label': '',
      'unit_data': {},
      'status': 'pending',
    });

    // 4. Assign default resident role
    await _client.from('user_roles').insert({
      'user_id': userId,
      'tenant_id': tenantId,
      'role_name': 'resident',
    });

    // 5. Call set-claims edge function to update JWT metadata
    await _updateClaims(userId, tenantId);

    // 6. Refresh session to get new JWT with tenant_id in claims
    await _client.auth.refreshSession();

    return _buildSession(_client.auth.currentSession!);
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  @override
  Future<AuthSession?> getCurrentSession() async {
    final session = _client.auth.currentSession;
    if (session == null) return null;

    final userId = session.user.id;

    // Load profile and roles
    final profile = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .single();

    final userRoles = await _client
        .from('user_roles')
        .select('role_name')
        .eq('user_id', userId);

    final tenantId = profile['tenant_id'] as String;
    final roleNames = (userRoles as List).map((r) => (r as Map<String, dynamic>)['role_name'] as String).toList();

    // Load role definitions
    List<Map<String, dynamic>> roleDefinitions = [];
    if (roleNames.isNotEmpty) {
      final defs = await _client
          .from('role_definitions')
          .select()
          .eq('tenant_id', tenantId)
          .inFilter('role_name', roleNames);
      roleDefinitions = List<Map<String, dynamic>>.from(defs);
    }

    final authContext = AuthContext.fromProfile(
      profile: profile,
      roleNames: roleNames,
      roleDefinitions: roleDefinitions,
    );

    return AuthSession(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken ?? '',
      userId: userId,
      authContext: authContext,
    );
  }

  @override
  Stream<AuthSession?> get authStateChanges {
    return _client.auth.onAuthStateChange.asyncMap((event) async {
      final session = event.session;
      if (session == null) return null;
      return _buildSession(session);
    });
  }

  /// Build an [AuthSession] from a Supabase session by loading
  /// the user's profile and role definitions.
  Future<AuthSession> _buildSession(Session session) async {
    final userId = session.user.id;

    // Load profile
    final profile = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .single();

    final tenantId = profile['tenant_id'] as String;

    // Load user's roles
    final userRoles = await _client
        .from('user_roles')
        .select('role_name')
        .eq('user_id', userId)
        .eq('tenant_id', tenantId);

    final roleNames =
        (userRoles as List).map((r) => r['role_name'] as String).toList();

    // Load role definitions with permissions
    List<Map<String, dynamic>> roleDefinitions = [];
    if (roleNames.isNotEmpty) {
      final defs = await _client
          .from('role_definitions')
          .select()
          .eq('tenant_id', tenantId)
          .inFilter('role_name', roleNames);
      roleDefinitions = List<Map<String, dynamic>>.from(defs);
    }

    final authContext = AuthContext.fromProfile(
      profile: profile,
      roleNames: roleNames,
      roleDefinitions: roleDefinitions,
    );

    return AuthSession(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken ?? '',
      userId: userId,
      authContext: authContext,
    );
  }

  /// Call the set-claims edge function to update JWT app_metadata.
  ///
  /// This is best-effort — if it fails, the app still works because
  /// get_tenant_id() in PostgreSQL falls back to profile lookup.
  /// But having claims in JWT is faster and more reliable for RLS.
  Future<void> _updateClaims(String userId, String tenantId) async {
    try {
      await _client.functions.invoke(
        'set-claims',
        body: {
          'user_id': userId,
          'tenant_id': tenantId,
        },
      );
    } catch (_) {
      // Best-effort: if edge function is not deployed or fails,
      // RLS still works via get_tenant_id() profile fallback.
    }
  }
}
