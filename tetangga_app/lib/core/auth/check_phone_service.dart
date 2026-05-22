import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

export 'check_phone_result.dart';
import 'check_phone_result.dart';

/// Normalizes a phone number to the canonical 08xx format.
///
/// Handles:
/// - Removing whitespace, hyphens, and parentheses
/// - Converting +62 prefix to 0
/// - Converting 62 prefix to 0
///
/// Examples:
///   "+62 812-3456-7890" → "081234567890"
///   "62812 3456 7890"  → "081234567890"
///   "0812-3456-7890"   → "081234567890"
String normalizePhone(String phone) {
  var cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
  if (cleaned.startsWith('+62')) {
    cleaned = '0${cleaned.substring(3)}';
  } else if (cleaned.startsWith('62')) {
    cleaned = '0${cleaned.substring(2)}';
  }
  return cleaned;
}

/// Service that checks a phone number's registration status
/// by calling the `check-phone` Edge Function.
///
/// Used during the login flow to determine whether the user should:
/// - Set a password (unclaimed/needs_reset)
/// - Enter their existing password (active)
/// - Contact their admin (not_found)
class CheckPhoneService {
  final SupabaseClient _client;

  /// Timeout duration for the Edge Function call.
  static const _timeout = Duration(seconds: 15);

  CheckPhoneService(this._client);

  /// Checks the status of a phone number.
  ///
  /// The phone number is normalized to 08xx format before sending.
  /// If [tenantId] is omitted, the backend searches across all tenants.
  /// Returns a [CheckPhoneResult] with the status, tenant_id, and optional
  /// display name and unit label.
  ///
  /// Throws [TimeoutException] if the request exceeds 15 seconds.
  /// Throws [CheckPhoneException] for server errors.
  Future<CheckPhoneResult> checkPhone(String phone, [String? tenantId]) async {
    final normalizedPhone = normalizePhone(phone);

    try {
      final body = <String, dynamic>{
        'phone': normalizedPhone,
      };
      if (tenantId != null && tenantId.isNotEmpty) {
        body['tenant_id'] = tenantId;
      }

      final response = await _client.functions
          .invoke(
            'check-phone',
            body: body,
          )
          .timeout(_timeout);

      final data = response.data;

      // The response data can be a String or already decoded Map
      final Map<String, dynamic> json;
      if (data is String) {
        json = jsonDecode(data) as Map<String, dynamic>;
      } else if (data is Map<String, dynamic>) {
        json = data;
      } else {
        throw CheckPhoneException('Respons tidak valid dari server');
      }

      // Check for error response
      if (json.containsKey('error')) {
        throw CheckPhoneException(
          json['error'] as String? ?? 'Terjadi kesalahan. Coba lagi.',
        );
      }

      return CheckPhoneResult.fromJson(json);
    } on TimeoutException {
      throw CheckPhoneException('Tidak ada koneksi internet');
    } on FunctionException catch (e) {
      throw CheckPhoneException(
        e.details?.toString() ?? 'Terjadi kesalahan. Coba lagi.',
      );
    } catch (e) {
      if (e is CheckPhoneException) rethrow;
      throw CheckPhoneException('Terjadi kesalahan. Coba lagi.');
    }
  }
}

/// Exception thrown when the check-phone operation fails.
class CheckPhoneException implements Exception {
  final String message;

  const CheckPhoneException(this.message);

  @override
  String toString() => message;
}
