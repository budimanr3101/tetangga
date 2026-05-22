import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

/// Maps authentication and network errors to user-friendly Indonesian messages.
///
/// This utility handles:
/// - Supabase [AuthException] error codes
/// - Edge Function error responses (passed as generic [Exception])
/// - Network/timeout errors
/// - Rate limiting (HTTP 429)
/// - Generic fallback for unknown errors
///
/// Usage:
/// ```dart
/// try {
///   await authService.signInWithPhone(phone, password);
/// } catch (e) {
///   final message = AuthErrorMapper.mapError(e);
///   emit(AuthError(message));
/// }
/// ```
class AuthErrorMapper {
  AuthErrorMapper._();

  // ---------------------------------------------------------------------------
  // Indonesian error messages
  // ---------------------------------------------------------------------------

  static const invalidPhoneFormat =
      'Format No HP tidak valid. Gunakan format 08xx (10-14 digit)';
  static const phoneAlreadyRegistered = 'No HP sudah terdaftar';
  static const phoneUsedByAnother = 'No HP sudah digunakan warga lain';
  static const passwordTooShort = 'Password minimal 6 karakter';
  static const accountAlreadyClaimed =
      'Akun sudah pernah dibuat. Coba login dengan password Anda.';
  static const phoneNotFound =
      'No HP belum terdaftar. Hubungi admin RT Anda untuk didaftarkan.';
  static const invalidCredentials = 'Password salah';
  static const rateLimited = 'Terlalu banyak percobaan. Tunggu 1 menit.';
  static const genericError = 'Terjadi kesalahan. Coba lagi.';
  static const networkTimeout = 'Tidak ada koneksi internet';

  // ---------------------------------------------------------------------------
  // Supabase error code mappings
  // ---------------------------------------------------------------------------

  /// Maps known Supabase Auth error codes to Indonesian messages.
  static const _supabaseErrorCodes = <String, String>{
    'invalid_credentials': invalidCredentials,
    'invalid_grant': invalidCredentials,
    'user_not_found': phoneNotFound,
    'email_not_confirmed': invalidCredentials,
    'over_request_rate_limit': rateLimited,
    'over_email_send_rate_limit': rateLimited,
    'too_many_requests': rateLimited,
    'user_already_exists': accountAlreadyClaimed,
    'email_exists': accountAlreadyClaimed,
    'weak_password': passwordTooShort,
    'same_password': 'Password baru harus berbeda dari password lama.',
  };

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Maps any exception to a user-friendly Indonesian error message.
  ///
  /// Handles the following exception types:
  /// - [AuthException] — Supabase auth errors with status codes
  /// - [TimeoutException] — Network timeout
  /// - [SocketException] — No internet connection
  /// - [Exception] — Generic or Edge Function errors
  ///
  /// For Edge Function errors, if the exception message already contains
  /// an Indonesian message from the backend, it is returned as-is.
  static String mapError(Object error) {
    if (error is AuthException) {
      return _mapAuthException(error);
    }

    if (error is TimeoutException) {
      return networkTimeout;
    }

    if (error is SocketException) {
      return networkTimeout;
    }

    // Check if the error message is already a known Indonesian message
    // (e.g., from CheckPhoneException or ClaimAccountException)
    final message = error.toString();
    if (_isKnownIndonesianMessage(message)) {
      return message;
    }

    // Check for rate limiting keywords in the message
    if (_isRateLimitError(message)) {
      return rateLimited;
    }

    // Check for network-related keywords
    if (_isNetworkError(message)) {
      return networkTimeout;
    }

    return genericError;
  }

  /// Maps a Supabase [AuthException] to an Indonesian message.
  ///
  /// Checks the error's status code and message content to determine
  /// the most appropriate user-facing message.
  static String _mapAuthException(AuthException error) {
    final message = error.message.toLowerCase();
    final statusCode = error.statusCode;

    // Check HTTP status code first
    if (statusCode == '429') {
      return rateLimited;
    }

    // Check for known error codes in the message
    for (final entry in _supabaseErrorCodes.entries) {
      if (message.contains(entry.key)) {
        return entry.value;
      }
    }

    // Check for common message patterns
    if (message.contains('invalid login credentials') ||
        message.contains('invalid authentication credentials')) {
      return invalidCredentials;
    }

    if (message.contains('email rate limit exceeded') ||
        message.contains('rate limit')) {
      return rateLimited;
    }

    if (message.contains('user not found') ||
        message.contains('no user found')) {
      return phoneNotFound;
    }

    if (message.contains('already registered') ||
        message.contains('already exists')) {
      return accountAlreadyClaimed;
    }

    if (message.contains('password') && message.contains('short')) {
      return passwordTooShort;
    }

    return genericError;
  }

  /// Checks if the message is already a known Indonesian error message
  /// that should be passed through without re-mapping.
  static bool _isKnownIndonesianMessage(String message) {
    const knownMessages = [
      invalidPhoneFormat,
      phoneAlreadyRegistered,
      phoneUsedByAnother,
      passwordTooShort,
      accountAlreadyClaimed,
      phoneNotFound,
      invalidCredentials,
      rateLimited,
      genericError,
      networkTimeout,
    ];
    return knownMessages.contains(message);
  }

  /// Checks if the error message indicates a rate limiting issue.
  static bool _isRateLimitError(String message) {
    final lower = message.toLowerCase();
    return lower.contains('rate limit') ||
        lower.contains('too many requests') ||
        lower.contains('429');
  }

  /// Checks if the error message indicates a network connectivity issue.
  static bool _isNetworkError(String message) {
    final lower = message.toLowerCase();
    return lower.contains('socketexception') ||
        lower.contains('connection refused') ||
        lower.contains('connection reset') ||
        lower.contains('network is unreachable') ||
        lower.contains('no internet') ||
        lower.contains('host lookup') ||
        lower.contains('connection timed out');
  }
}
