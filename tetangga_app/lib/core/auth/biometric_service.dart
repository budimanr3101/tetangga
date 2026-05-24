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
  // Stores the user's explicit opt-in. Only [enable] writes this; [disable]
  // clears it. This is intentionally a separate key from older builds so that
  // any leftover state from when [saveCredentials] used to auto-enable does
  // NOT carry over: existing users will appear as "not enabled" until they
  // explicitly turn it on from settings.
  static const _enabledKey = 'biometric_enabled_v2';
  // Legacy key from older builds that auto-enabled on login. Cleared on
  // disable() so it can't accidentally resurrect the old behaviour.
  static const _legacyEnabledKey = 'biometric_enabled';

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
  ///
  /// IMPORTANT: this does NOT enable biometric login. It only stores the
  /// credentials securely so that if the user later opts in via the biometric
  /// settings, no re-entry is required. Biometric login is enabled exclusively
  /// through [enable] (called from the user-facing settings toggle).
  static Future<void> saveCredentials(String email, String password) async {
    await _storage.write(key: _emailKey, value: email);
    await _storage.write(key: _passwordKey, value: password);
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
    await _storage.delete(key: _enabledKey);
    // Also clear the legacy key so old auto-enabled state can't come back.
    await _storage.delete(key: _legacyEnabledKey);
  }

  /// Enable biometric (credentials must be saved separately).
  static Future<void> enable() async {
    await _storage.write(key: _enabledKey, value: 'true');
  }
}
