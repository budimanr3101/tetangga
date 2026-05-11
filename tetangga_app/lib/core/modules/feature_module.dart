import 'package:flutter/material.dart';
import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/modules/module_notification_type.dart';
import 'package:tetangga_app/core/modules/module_permission.dart';

/// Contract that every feature module must implement.
///
/// The Core Platform uses this interface to register, activate,
/// and mount modules into the UI shell. Modules declare their
/// metadata, dependencies, permissions, and notification types.
abstract class FeatureModule {
  /// Unique identifier for this module (e.g., 'papan_warga').
  String get moduleId;

  /// Human-readable name shown in navigation and settings.
  String get displayName;

  /// Semantic version string (e.g., '1.0.0').
  String get version;

  /// List of module IDs that must be active before this module.
  List<String> get dependencies;

  /// Icon displayed in navigation bars and module listings.
  IconData get icon;

  /// Route path for go_router integration (e.g., '/papan-warga').
  String get routePath;

  /// Permissions this module declares and checks at runtime.
  List<ModulePermission> get permissions;

  /// Notification types this module can emit.
  List<ModuleNotificationType> get notificationTypes;

  /// Initialize the module with platform services.
  ///
  /// Called when the module is activated for a tenant.
  Future<void> initialize(CoreServices services);

  /// Build the root widget for this module's route.
  Widget buildRoot(BuildContext context);

  /// Clean up resources when the module is deactivated.
  Future<void> dispose();
}
