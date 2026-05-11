import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_context.dart';
import 'transfer_log_repository.dart';

/// Service for transferring a resident's account to a new phone number.
///
/// This is an admin-only operation that:
/// 1. Updates the phone number in the profiles table
/// 2. Updates the Supabase Auth email (phone mapped to email)
/// 3. Revokes all existing sessions for the user
/// 4. Creates an audit log entry with masked phone numbers
class AccountTransferService {
  final SupabaseClient _client;
  final AuthContext _authContext;
  final TransferLogRepository _transferLogRepository;

  AccountTransferService(
    this._client,
    this._authContext,
    this._transferLogRepository,
  );

  /// Transfer a resident's account to a new phone number.
  ///
  /// Only admin or super_admin roles can perform this operation.
  /// Throws [AccountTransferException] if the caller lacks permission
  /// or if the transfer fails.
  Future<void> transferAccount({
    required String residentId,
    required String newPhoneNumber,
  }) async {
    // 1. Verify caller is admin or super_admin
    if (!_authContext.hasRole('admin') &&
        !_authContext.hasRole('super_admin')) {
      throw AccountTransferException(
        'Hanya admin yang dapat melakukan transfer akun.',
      );
    }

    // 2. Get current profile to retrieve old phone
    final profileResponse = await _client
        .from('profiles')
        .select('phone')
        .eq('id', residentId)
        .maybeSingle();

    if (profileResponse == null) {
      throw AccountTransferException(
        'Profil warga tidak ditemukan.',
      );
    }

    final oldPhone = profileResponse['phone'] as String;

    // 3. Mask old and new phone numbers for audit
    final oldPhoneMasked = maskPhone(oldPhone);
    final newPhoneMasked = maskPhone(newPhoneNumber);

    // 4. Update phone in profiles table
    await _client
        .from('profiles')
        .update({'phone': newPhoneNumber})
        .eq('id', residentId);

    // 5. Update the Supabase Auth email (phone → email mapping)
    final newEmail = _phoneToEmail(newPhoneNumber);
    await _client.functions.invoke(
      'set-claims',
      body: {
        'user_id': residentId,
        'tenant_id': _authContext.tenantId,
      },
    );

    // Update auth user email via admin API (edge function)
    await _client.functions.invoke(
      'revoke-sessions',
      body: {
        'user_id': residentId,
        'new_email': newEmail,
      },
    );

    // 7. Insert audit log entry
    await _transferLogRepository.createEntry(
      residentId: residentId,
      oldPhoneMasked: oldPhoneMasked,
      newPhoneMasked: newPhoneMasked,
      performedBy: _authContext.userId,
    );
  }

  /// Mask a phone number for audit logging.
  ///
  /// Shows first 4 and last 4 digits, masks middle with ***.
  /// Example: "08123456789" → "0812***6789"
  /// Example: "081234567890" → "0812***7890"
  ///
  /// If the phone number is 8 characters or fewer, masks all but
  /// the first 2 and last 2 characters.
  static String maskPhone(String phone) {
    // Remove any whitespace
    final cleaned = phone.replaceAll(RegExp(r'\s'), '');

    if (cleaned.length <= 4) {
      return cleaned;
    }

    if (cleaned.length <= 8) {
      final first = cleaned.substring(0, 2);
      final last = cleaned.substring(cleaned.length - 2);
      return '$first***$last';
    }

    final first = cleaned.substring(0, 4);
    final last = cleaned.substring(cleaned.length - 4);
    return '$first***$last';
  }

  /// Convert phone number to email format for Supabase Auth.
  String _phoneToEmail(String phone) {
    final normalized = phone.replaceAll(RegExp(r'[\s\-\+]'), '');
    return '$normalized@tetangga.app';
  }
}

/// Exception thrown when an account transfer operation fails.
class AccountTransferException implements Exception {
  final String message;

  const AccountTransferException(this.message);

  @override
  String toString() => 'AccountTransferException: $message';
}
