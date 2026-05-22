import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import 'package:tetangga_app/core/auth/auth_error_mapper.dart';

void main() {
  group('AuthErrorMapper.mapError', () {
    group('Supabase AuthException mapping', () {
      test('maps invalid_credentials to "Password salah"', () {
        final error = AuthException('invalid_credentials');
        expect(
          AuthErrorMapper.mapError(error),
          AuthErrorMapper.invalidCredentials,
        );
      });

      test('maps "Invalid login credentials" message to "Password salah"', () {
        final error = AuthException('Invalid login credentials');
        expect(
          AuthErrorMapper.mapError(error),
          AuthErrorMapper.invalidCredentials,
        );
      });

      test('maps user_not_found to phone not found message', () {
        final error = AuthException('user_not_found');
        expect(
          AuthErrorMapper.mapError(error),
          AuthErrorMapper.phoneNotFound,
        );
      });

      test('maps user_already_exists to account already claimed', () {
        final error = AuthException('user_already_exists');
        expect(
          AuthErrorMapper.mapError(error),
          AuthErrorMapper.accountAlreadyClaimed,
        );
      });

      test('maps over_request_rate_limit to rate limited message', () {
        final error = AuthException('over_request_rate_limit');
        expect(
          AuthErrorMapper.mapError(error),
          AuthErrorMapper.rateLimited,
        );
      });

      test('maps HTTP 429 status code to rate limited message', () {
        final error = AuthException('Too many requests', statusCode: '429');
        expect(
          AuthErrorMapper.mapError(error),
          AuthErrorMapper.rateLimited,
        );
      });

      test('maps weak_password to password too short message', () {
        final error = AuthException('weak_password');
        expect(
          AuthErrorMapper.mapError(error),
          AuthErrorMapper.passwordTooShort,
        );
      });

      test('maps unknown AuthException to generic error', () {
        final error = AuthException('some_unknown_error_code');
        expect(
          AuthErrorMapper.mapError(error),
          AuthErrorMapper.genericError,
        );
      });
    });

    group('Network and timeout errors', () {
      test('maps TimeoutException to network timeout message', () {
        final error = TimeoutException('Connection timed out');
        expect(
          AuthErrorMapper.mapError(error),
          AuthErrorMapper.networkTimeout,
        );
      });

      test('maps SocketException to network timeout message', () {
        final error = const SocketException('Connection refused');
        expect(
          AuthErrorMapper.mapError(error),
          AuthErrorMapper.networkTimeout,
        );
      });
    });

    group('Known Indonesian messages pass-through', () {
      test('passes through "Password salah" unchanged', () {
        final error = Exception(AuthErrorMapper.invalidCredentials);
        // Exception.toString() returns "Exception: <message>"
        // But if the error IS the message string itself, it passes through
        expect(
          AuthErrorMapper.mapError(
            _SimpleException(AuthErrorMapper.invalidCredentials),
          ),
          AuthErrorMapper.invalidCredentials,
        );
      });

      test('passes through rate limited message unchanged', () {
        expect(
          AuthErrorMapper.mapError(
            _SimpleException(AuthErrorMapper.rateLimited),
          ),
          AuthErrorMapper.rateLimited,
        );
      });

      test('passes through network timeout message unchanged', () {
        expect(
          AuthErrorMapper.mapError(
            _SimpleException(AuthErrorMapper.networkTimeout),
          ),
          AuthErrorMapper.networkTimeout,
        );
      });

      test('passes through phone not found message unchanged', () {
        expect(
          AuthErrorMapper.mapError(
            _SimpleException(AuthErrorMapper.phoneNotFound),
          ),
          AuthErrorMapper.phoneNotFound,
        );
      });

      test('passes through account already claimed message unchanged', () {
        expect(
          AuthErrorMapper.mapError(
            _SimpleException(AuthErrorMapper.accountAlreadyClaimed),
          ),
          AuthErrorMapper.accountAlreadyClaimed,
        );
      });
    });

    group('Generic error fallback', () {
      test('maps unknown exception to generic error', () {
        final error = Exception('Something unexpected happened');
        expect(
          AuthErrorMapper.mapError(error),
          AuthErrorMapper.genericError,
        );
      });

      test('maps FormatException to generic error', () {
        final error = const FormatException('Bad format');
        expect(
          AuthErrorMapper.mapError(error),
          AuthErrorMapper.genericError,
        );
      });
    });

    group('Rate limit detection from message content', () {
      test('detects "rate limit" in error message', () {
        expect(
          AuthErrorMapper.mapError(
            _SimpleException('Email rate limit exceeded'),
          ),
          AuthErrorMapper.rateLimited,
        );
      });

      test('detects "too many requests" in error message', () {
        expect(
          AuthErrorMapper.mapError(
            _SimpleException('too many requests, please wait'),
          ),
          AuthErrorMapper.rateLimited,
        );
      });
    });

    group('Network error detection from message content', () {
      test('detects "connection refused" in error message', () {
        expect(
          AuthErrorMapper.mapError(
            _SimpleException('connection refused by host'),
          ),
          AuthErrorMapper.networkTimeout,
        );
      });

      test('detects "host lookup" failure in error message', () {
        expect(
          AuthErrorMapper.mapError(
            _SimpleException('Failed host lookup: api.example.com'),
          ),
          AuthErrorMapper.networkTimeout,
        );
      });
    });
  });

  group('AuthErrorMapper constants', () {
    test('all error messages are non-empty', () {
      expect(AuthErrorMapper.invalidPhoneFormat, isNotEmpty);
      expect(AuthErrorMapper.phoneAlreadyRegistered, isNotEmpty);
      expect(AuthErrorMapper.phoneUsedByAnother, isNotEmpty);
      expect(AuthErrorMapper.passwordTooShort, isNotEmpty);
      expect(AuthErrorMapper.accountAlreadyClaimed, isNotEmpty);
      expect(AuthErrorMapper.phoneNotFound, isNotEmpty);
      expect(AuthErrorMapper.invalidCredentials, isNotEmpty);
      expect(AuthErrorMapper.rateLimited, isNotEmpty);
      expect(AuthErrorMapper.genericError, isNotEmpty);
      expect(AuthErrorMapper.networkTimeout, isNotEmpty);
    });

    test('error messages match design doc specifications', () {
      expect(
        AuthErrorMapper.invalidPhoneFormat,
        'Format No HP tidak valid. Gunakan format 08xx (10-14 digit)',
      );
      expect(AuthErrorMapper.phoneAlreadyRegistered, 'No HP sudah terdaftar');
      expect(
        AuthErrorMapper.phoneUsedByAnother,
        'No HP sudah digunakan warga lain',
      );
      expect(AuthErrorMapper.passwordTooShort, 'Password minimal 6 karakter');
      expect(
        AuthErrorMapper.accountAlreadyClaimed,
        'Akun sudah pernah dibuat. Coba login dengan password Anda.',
      );
      expect(
        AuthErrorMapper.phoneNotFound,
        'No HP belum terdaftar. Hubungi admin RT Anda untuk didaftarkan.',
      );
      expect(AuthErrorMapper.invalidCredentials, 'Password salah');
      expect(
        AuthErrorMapper.rateLimited,
        'Terlalu banyak percobaan. Tunggu 1 menit.',
      );
      expect(AuthErrorMapper.genericError, 'Terjadi kesalahan. Coba lagi.');
      expect(AuthErrorMapper.networkTimeout, 'Tidak ada koneksi internet');
    });
  });
}

/// A simple exception that returns its message directly from [toString].
/// Used to simulate exceptions from services like CheckPhoneException
/// and ClaimAccountException which override toString to return the message.
class _SimpleException implements Exception {
  final String message;
  const _SimpleException(this.message);

  @override
  String toString() => message;
}
