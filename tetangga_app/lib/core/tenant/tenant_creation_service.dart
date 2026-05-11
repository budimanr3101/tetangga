import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/auth_service.dart';
import 'tenant_config.dart';

/// Result of a successful tenant creation.
class TenantCreationResult {
  final TenantConfig tenantConfig;
  final String inviteCode;

  const TenantCreationResult({
    required this.tenantConfig,
    required this.inviteCode,
  });
}

/// Service for creating new tenants with full provisioning.
///
/// Handles the complete tenant setup flow:
/// 1. Create tenant record with defaults based on community type
/// 2. Generate unique invite code
/// 3. Seed default roles, tags, and expenditure categories
/// 4. Create initial admin auth user and profile
///
/// Typically called from the admin panel by platform super admins.
class TenantCreationService {
  final SupabaseClient _client;

  static const _codeLength = 8;
  static const _codeChars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  TenantCreationService(this._client);

  /// Create a new tenant with full provisioning.
  ///
  /// [name] - Community display name
  /// [communityType] - Type of community (cluster, apartment, kampung)
  /// [initialAdminPhone] - Phone number for the initial admin account
  /// [initialAdminName] - Display name for the initial admin
  /// [initialAdminPassword] - Password for the initial admin account
  Future<TenantCreationResult> createTenant({
    required String name,
    required CommunityType communityType,
    required String initialAdminPhone,
    required String initialAdminName,
    required String initialAdminPassword,
  }) async {
    // 1. Generate unique invite code
    final inviteCode = await generateInviteCode();

    // 2. Insert tenant record with defaults
    final tenantData = {
      'name': name,
      'community_type': communityType.name,
      'invite_code': inviteCode,
      'branding': {
        'primary_color': '#0D9488',
        'secondary_color': '#F59E0B',
      },
      'terminology': getDefaultTerminology(communityType),
      'structural_hierarchy': getDefaultHierarchy(communityType),
      'active_module_ids': ['papan_warga', 'pengumuman', 'iuran'],
      'settings': {'require_admin_approval': true},
    };

    final tenantResponse = await _client
        .from('tenants')
        .insert(tenantData)
        .select()
        .single();

    final tenantId = tenantResponse['id'] as String;

    // 3. Seed default roles
    await _seedDefaultRoles(tenantId);

    // 4. Seed default tags
    await _seedDefaultTags(tenantId, communityType);

    // 5. Seed default expenditure categories
    await _seedDefaultExpenditureCategories(tenantId);

    // 6. Create initial admin auth user
    final adminUserId = await _createInitialAdminUser(
      phone: initialAdminPhone,
      password: initialAdminPassword,
    );

    // 7. Create initial admin profile with super_admin role
    await _createInitialAdminProfile(
      userId: adminUserId,
      tenantId: tenantId,
      displayName: initialAdminName,
      phone: initialAdminPhone,
    );

    final tenantConfig = TenantConfig.fromJson(tenantResponse);

    return TenantCreationResult(
      tenantConfig: tenantConfig,
      inviteCode: inviteCode,
    );
  }

  /// Generate a unique 8-character uppercase alphanumeric invite code.
  ///
  /// Checks uniqueness against existing tenant invite codes.
  Future<String> generateInviteCode() async {
    final random = Random();

    while (true) {
      final code = String.fromCharCodes(
        Iterable.generate(
          _codeLength,
          (_) => _codeChars.codeUnitAt(random.nextInt(_codeChars.length)),
        ),
      );

      // Check uniqueness
      final existing = await _client
          .from('tenants')
          .select('id')
          .eq('invite_code', code)
          .maybeSingle();

      if (existing == null) {
        return code;
      }
    }
  }

  /// Get default terminology mappings for a community type.
  ///
  /// Returns a map of generic terms to community-specific terms.
  static Map<String, String> getDefaultTerminology(CommunityType type) {
    switch (type) {
      case CommunityType.cluster:
        return {'unit': 'Rumah', 'block': 'Blok', 'zone': 'Cluster'};
      case CommunityType.apartment:
        return {'unit': 'Unit', 'block': 'Tower', 'zone': 'Lantai'};
      case CommunityType.kampung:
        return {'unit': 'Rumah', 'block': 'RT', 'zone': 'RW'};
    }
  }

  /// Get default structural hierarchy for a community type.
  ///
  /// Defines the address structure levels for the community.
  static List<String> getDefaultHierarchy(CommunityType type) {
    switch (type) {
      case CommunityType.cluster:
        return ['blok', 'nomor'];
      case CommunityType.apartment:
        return ['tower', 'lantai', 'unit'];
      case CommunityType.kampung:
        return ['rt', 'rw', 'nomor'];
    }
  }

  /// Seed default role definitions for a new tenant.
  Future<void> _seedDefaultRoles(String tenantId) async {
    final roles = [
      {
        'tenant_id': tenantId,
        'role_name': 'super_admin',
        'display_name': 'Super Admin',
        'permissions': [
          'manage_tenant',
          'manage_roles',
          'manage_residents',
          'manage_modules',
          'create_announcement',
          'manage_announcement',
          'manage_iuran',
          'manage_expenditure',
          'moderate_posts',
          'view_reports',
        ],
      },
      {
        'tenant_id': tenantId,
        'role_name': 'admin',
        'display_name': 'Admin',
        'permissions': [
          'manage_residents',
          'create_announcement',
          'manage_announcement',
          'manage_iuran',
          'manage_expenditure',
          'moderate_posts',
          'view_reports',
        ],
      },
      {
        'tenant_id': tenantId,
        'role_name': 'resident',
        'display_name': 'Warga',
        'permissions': [
          'create_post',
          'create_comment',
          'view_announcements',
          'view_iuran',
        ],
      },
    ];

    await _client.from('role_definitions').insert(roles);
  }

  /// Seed default tags based on community type.
  ///
  /// Calls the `seed_default_tags` SQL function if available,
  /// otherwise inserts tags directly.
  Future<void> _seedDefaultTags(
    String tenantId,
    CommunityType communityType,
  ) async {
    try {
      await _client.rpc('seed_default_tags', params: {
        'p_tenant_id': tenantId,
        'p_community_type': communityType.name,
      });
    } on PostgrestException {
      // Fallback: insert tags directly if the RPC function doesn't exist
      final tags = _getDefaultTags(communityType);
      final tagRecords = <Map<String, dynamic>>[];
      for (var i = 0; i < tags.length; i++) {
        tagRecords.add({
          'tenant_id': tenantId,
          'name': tags[i],
          'display_name': tags[i],
          'sort_order': i,
          'is_active': true,
        });
      }

      await _client.from('papan_warga_tags').insert(tagRecords);
    }
  }

  /// Get default tag names for a community type.
  List<String> _getDefaultTags(CommunityType type) {
    switch (type) {
      case CommunityType.cluster:
        return ['info', 'jual-beli', 'kehilangan', 'diskusi', 'keamanan'];
      case CommunityType.apartment:
        return [
          'info',
          'jual-beli',
          'kehilangan',
          'diskusi',
          'fasilitas',
          'parkir',
        ];
      case CommunityType.kampung:
        return [
          'info',
          'jual-beli',
          'kehilangan',
          'diskusi',
          'gotong-royong',
        ];
    }
  }

  /// Seed default expenditure categories for a new tenant.
  Future<void> _seedDefaultExpenditureCategories(String tenantId) async {
    final categories = ['Keamanan', 'Kebersihan', 'Perbaikan', 'Lain-lain'];

    final records = <Map<String, dynamic>>[];
    for (final category in categories) {
      records.add({
        'tenant_id': tenantId,
        'name': category,
        'is_active': true,
      });
    }

    await _client.from('iuran_expenditure_categories').insert(records);
  }

  /// Create the initial admin auth user via Supabase Auth.
  ///
  /// Returns the created user's ID.
  Future<String> _createInitialAdminUser({
    required String phone,
    required String password,
  }) async {
    final email = SupabaseAuthService.phoneToEmail(phone);

    final response = await _client.auth.admin.createUser(
      AdminUserAttributes(
        email: email,
        password: password,
        emailConfirm: true,
        userMetadata: {'phone': phone},
      ),
    );

    return response.user!.id;
  }

  /// Create the initial admin profile and assign super_admin role.
  Future<void> _createInitialAdminProfile({
    required String userId,
    required String tenantId,
    required String displayName,
    required String phone,
  }) async {
    // Create profile
    await _client.from('profiles').insert({
      'id': userId,
      'tenant_id': tenantId,
      'display_name': displayName,
      'phone': phone,
      'unit_label': '',
      'unit_data': {},
      'status': 'active',
    });

    // Assign super_admin role
    await _client.from('user_roles').insert({
      'user_id': userId,
      'tenant_id': tenantId,
      'role_name': 'super_admin',
    });
  }
}
