import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Service for biometric authentication (Face ID / Fingerprint).
///
/// Flow:
/// 1. After successful login, save credentials to secure storage
/// 2. On next app open, check if biometric is available + credentials saved
/// 3. If yes, prompt biometric → auto-login with saved credentials
class BiometricService {
  static const _storage = FlutterSecureStorage();
  static const _emailKey = 'biometric_email';
  static const _passwordKey = 'biometric_password';
  static const _enabledKey = 'biometric_enabled';

  static final _localAuth = LocalAuthentication();

  /// Check if device supports biometric and user has enabled it.
  static Future<bool> isAvailable() async {
    // Skip on web
    if (kIsWeb) return false;

    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      if (!canCheck || !isDeviceSupported) return false;

      final enabled = await _storage.read(key: _enabledKey);
      return enabled == 'true';
    } catch (_) {
      return false;
    }
  }

  /// Check if biometric hardware is available (even if not enabled yet).
  static Future<bool> isHardwareAvailable() async {
    if (kIsWeb) return false;
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      return canCheck && isDeviceSupported;
    } catch (_) {
      return false;
    }
  }

  /// Check if credentials are saved.
  static Future<bool> hasCredentials() async {
    final email = await _storage.read(key: _emailKey);
    return email != null && email.isNotEmpty;
  }

  /// Save credentials after successful login.
  static Future<void> saveCredentials(String email, String password) async {
    await _storage.write(key: _emailKey, value: email);
    await _storage.write(key: _passwordKey, value: password);
    await _storage.write(key: _enabledKey, value: 'true');
  }

  /// Get saved credentials (after biometric verification).
  static Future<({String email, String password})?> getCredentials() async {
    final email = await _storage.read(key: _emailKey);
    final password = await _storage.read(key: _passwordKey);
    if (email == null || password == null) return null;
    return (email: email, password: password);
  }

  /// Authenticate with biometric.
  static Future<bool> authenticate() async {
    if (kIsWeb) return false;
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Masuk ke Tetangga',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  /// Disable biometric and clear saved credentials.
  static Future<void> disable() async {
    await _storage.delete(key: _emailKey);
    await _storage.delete(key: _passwordKey);
    await _storage.write(key: _enabledKey, value: 'false');
  }

  /// Enable biometric (credentials must be saved separately).
  static Future<void> enable() async {
    await _storage.write(key: _enabledKey, value: 'true');
  }
}
