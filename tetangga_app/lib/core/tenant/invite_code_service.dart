import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Service for managing tenant invite codes.
///
/// Handles invite code operations: retrieval, regeneration,
/// enabling/disabling, and validation during resident onboarding.
class InviteCodeService {
  final SupabaseClient _client;
  final String tenantId;

  static const _codeLength = 8;
  static const _codeChars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  InviteCodeService(this._client, {required this.tenantId});

  /// Get the current invite code for the tenant.
  ///
  /// Returns an empty string if the code is disabled.
  Future<String> getCurrentCode() async {
    final response = await _client
        .from('tenants')
        .select('invite_code')
        .eq('id', tenantId)
        .single();

    return response['invite_code'] as String? ?? '';
  }

  /// Generate a new unique invite code and update the tenant record.
  ///
  /// Invalidates the previous code. Returns the new code.
  Future<String> regenerateCode() async {
    final newCode = await _generateUniqueCode();

    await _client
        .from('tenants')
        .update({'invite_code': newCode})
        .eq('id', tenantId);

    return newCode;
  }

  /// Disable the invite code by setting it to an empty string.
  ///
  /// Prevents new registrations until the code is re-enabled.
  Future<void> disableCode() async {
    await _client
        .from('tenants')
        .update({'invite_code': ''})
        .eq('id', tenantId);
  }

  /// Enable the invite code by regenerating it.
  ///
  /// If the code is currently disabled (empty), generates a new one.
  /// If already enabled, returns the current code.
  Future<String> enableCode() async {
    final currentCode = await getCurrentCode();
    if (currentCode.isNotEmpty) {
      return currentCode;
    }
    return regenerateCode();
  }

  /// Validate an invite code against all active tenants.
  ///
  /// Returns the tenant ID if the code matches an active tenant,
  /// or `null` if no match is found.
  /// This is a static-like operation that doesn't depend on [tenantId].
  Future<String?> validateCode(String code) async {
    if (code.isEmpty) return null;

    final response = await _client
        .from('tenants')
        .select('id')
        .eq('invite_code', code.toUpperCase())
        .maybeSingle();

    if (response == null) return null;
    return response['id'] as String;
  }

  /// Generate a unique 8-character uppercase alphanumeric code.
  Future<String> _generateUniqueCode() async {
    final random = Random();

    while (true) {
      final code = String.fromCharCodes(
        Iterable.generate(
          _codeLength,
          (_) => _codeChars.codeUnitAt(random.nextInt(_codeChars.length)),
        ),
      );

      // Check uniqueness across all tenants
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
}
