import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'claim_account_result.dart';

/// Service for claiming a pre-registered account via the claim-account Edge Function.
///
/// When a resident who was pre-registered by their Admin RT opens the app
/// for the first time, they set a password to activate their account.
/// This service calls the `claim-account` Edge Function which:
/// 1. Creates a Supabase Auth user with email "{phone}@tetangga.app"
/// 2. Creates a profile with the pre-registered data
/// 3. Assigns the role from the pre-registration record
/// 4. Marks the pre_registered_residents record as claimed
///
/// After a successful claim, the Mobile App uses the returned [ClaimAccountResult.email]
/// and the password to perform auto sign-in via Supabase Auth.
class ClaimAccountService {
  final SupabaseClient _client;

  /// Timeout duration for the Edge Function call.
  static const _timeout = Duration(seconds: 15);

  ClaimAccountService(this._client);

  /// Claim a pre-registered account by setting a password.
  ///
  /// [phone] — The resident's phone number (any format: 08xx, +628xx, 628xx).
  /// [password] — The password chosen by the resident (min 6 characters).
  /// [tenantId] — The tenant UUID for the community.
  ///
  /// Returns a [ClaimAccountResult] with the new user's details on success.
  ///
  /// Throws [ClaimAccountException] with an Indonesian error message on failure:
  /// - "Password minimal 6 karakter" (password too short)
  /// - "No HP belum terdaftar. Hubungi admin RT Anda." (phone not found)
  /// - "Akun sudah pernah dibuat. Coba login dengan password Anda." (already claimed)
  /// - "Tidak ada koneksi internet" (timeout/network error)
  /// - "Terjadi kesalahan. Coba lagi." (generic error)
  Future<ClaimAccountResult> claimAccount(
    String phone,
    String password,
    String tenantId,
  ) async {
    final normalizedPhone = _normalizePhone(phone);

    try {
      final response = await _client.functions
          .invoke(
            'claim-account',
            body: {
              'phone': normalizedPhone,
              'password': password,
              'tenant_id': tenantId,
            },
          )
          .timeout(_timeout);

      if (response.status != 200) {
        final errorMessage = _extractErrorMessage(response);
        throw ClaimAccountException(errorMessage);
      }

      final data = response.data as Map<String, dynamic>;
      final result = ClaimAccountResult.fromJson(data);

      await _setClaims(result.userId, tenantId);

      return result;
    } on TimeoutException {
      throw ClaimAccountException('Tidak ada koneksi internet');
    } on FunctionException catch (e) {
      throw ClaimAccountException(_extractFunctionExceptionMessage(e));
    } on ClaimAccountException {
      rethrow;
    } catch (e) {
      throw ClaimAccountException('Terjadi kesalahan. Coba lagi.');
    }
  }

  Future<void> _setClaims(String userId, String tenantId) async {
    await _client.functions
        .invoke('set-claims', body: {'user_id': userId, 'tenant_id': tenantId})
        .timeout(_timeout);
  }

  /// Extracts a user-friendly error message from the Edge Function response.
  String _extractErrorMessage(FunctionResponse response) {
    try {
      if (response.data is Map) {
        final error = response.data['error'];
        if (error is String && error.isNotEmpty) {
          return error;
        }
      }
    } catch (_) {
      // Fall through to generic message
    }
    return 'Terjadi kesalahan. Coba lagi.';
  }

  String _extractFunctionExceptionMessage(FunctionException exception) {
    final details = exception.details;
    if (details is Map) {
      final error = details['error'];
      if (error is String && error.isNotEmpty) {
        return error;
      }

      final message = details['message'];
      if (message is String && message.isNotEmpty) {
        return message;
      }
    }

    return 'Terjadi kesalahan. Coba lagi.';
  }

  /// Normalizes a phone number to 08xx format.
  ///
  /// Handles:
  /// - +62 prefix → 0
  /// - 62 prefix → 0
  /// - Removes whitespace, hyphens, parentheses
  static String _normalizePhone(String phone) {
    var cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleaned.startsWith('+62')) {
      cleaned = '0${cleaned.substring(3)}';
    } else if (cleaned.startsWith('62')) {
      cleaned = '0${cleaned.substring(2)}';
    }
    return cleaned;
  }
}

/// Exception thrown when account claiming fails.
///
/// The [message] is always in Indonesian and suitable for display to the user.
class ClaimAccountException implements Exception {
  final String message;

  const ClaimAccountException(this.message);

  @override
  String toString() => message;
}
