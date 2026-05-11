import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// Firebase Cloud Messaging configuration and initialization.
///
/// Call [FcmConfig.initialize] during app startup to set up
/// push notification handling.
class FcmConfig {
  const FcmConfig._();

  /// Initialize Firebase and configure FCM.
  ///
  /// Must be called after `WidgetsFlutterBinding.ensureInitialized()`.
  static Future<void> initialize() async {
    await Firebase.initializeApp();

    // Request notification permissions (iOS)
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // Set foreground notification presentation options
    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  /// Get the current FCM device token.
  ///
  /// Returns null if the token is not available (e.g., permissions denied).
  static Future<String?> getToken() async {
    return FirebaseMessaging.instance.getToken();
  }

  /// Listen for token refresh events.
  ///
  /// When the token changes, the new token should be sent to the server
  /// to update the device_tokens table.
  static Stream<String> get onTokenRefresh {
    return FirebaseMessaging.instance.onTokenRefresh;
  }

  /// Handle background messages.
  ///
  /// This must be a top-level function (not a class method or closure).
  static Future<void> handleBackgroundMessage(RemoteMessage message) async {
    // Background message handling is minimal — just ensure Firebase is initialized.
    await Firebase.initializeApp();
  }
}
