import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure token storage using platform-native Keychain (iOS) / Keystore (Android).
///
/// Stores Supabase session tokens (access + refresh) encrypted at rest.
/// Uses `flutter_secure_storage` which delegates to:
/// - iOS: Keychain Services
/// - Android: EncryptedSharedPreferences (API 23+) / Keystore
class SecureTokenStorage {
  final FlutterSecureStorage _storage;

  static const String _accessTokenKey = 'tetangga_access_token';
  static const String _refreshTokenKey = 'tetangga_refresh_token';

  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock,
              ),
            );

  /// Save the session tokens to secure storage.
  Future<void> saveSession(String accessToken, String refreshToken) async {
    await Future.wait([
      _storage.write(key: _accessTokenKey, value: accessToken),
      _storage.write(key: _refreshTokenKey, value: refreshToken),
    ]);
  }

  /// Retrieve stored session tokens.
  ///
  /// Returns a record with `accessToken` and `refreshToken`,
  /// or `null` if no session is stored.
  Future<({String accessToken, String refreshToken})?> getSession() async {
    final results = await Future.wait([
      _storage.read(key: _accessTokenKey),
      _storage.read(key: _refreshTokenKey),
    ]);

    final accessToken = results[0];
    final refreshToken = results[1];

    if (accessToken == null || refreshToken == null) return null;

    return (accessToken: accessToken, refreshToken: refreshToken);
  }

  /// Remove all stored session tokens.
  Future<void> clearSession() async {
    await Future.wait([
      _storage.delete(key: _accessTokenKey),
      _storage.delete(key: _refreshTokenKey),
    ]);
  }
}
