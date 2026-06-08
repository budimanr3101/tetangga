import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/modules/feature_module.dart';
import 'package:tetangga_app/core/tenant/tenant_config.dart';

/// Exception thrown when a module operation fails.
class ModuleException implements Exception {
  final String message;
  const ModuleException(this.message);

  @override
  String toString() => 'ModuleException: $message';
}

/// Registry of all available feature modules.
///
/// Modules are registered at compile time (passed to the constructor).
/// Activation and deactivation happen at runtime based on tenant config.
/// Dependency validation ensures modules are activated in the correct order.
class ModuleRegistry {
  final Map<String, FeatureModule> _registered;
  final Map<String, FeatureModule> _active = {};

  /// Create a registry with the given compile-time module list.
  ModuleRegistry(List<FeatureModule> modules)
      : _registered = {for (final m in modules) m.moduleId: m};

  /// All registered modules (regardless of activation state).
  List<FeatureModule> get registeredModules => _registered.values.toList();

  /// Currently active modules.
  List<FeatureModule> get activeModules => _active.values.toList();

  /// Filter registered modules by the tenant's active module IDs.
  ///
  /// Returns only modules that are both registered and listed in
  /// the tenant config's [activeModuleIds].
  List<FeatureModule> getActiveModules(TenantConfig config) {
    return config.activeModuleIds
        .where(_registered.containsKey)
        .map((id) => _registered[id]!)
        .toList();
  }

  /// Activate a module by ID.
  ///
  /// Validates that all declared dependencies are already active
  /// before calling [FeatureModule.initialize]. Throws [ModuleException]
  /// if the module is not registered or dependencies are unmet.
  Future<void> activateModule(String moduleId, CoreServices services) async {
    final module = _registered[moduleId];
    if (module == null) {
      throw ModuleException('Module "$moduleId" is not registered');
    }

    if (_active.containsKey(moduleId)) {
      return; // Already active, no-op
    }

    // Validate dependencies
    for (final depId in module.dependencies) {
      if (!_active.containsKey(depId)) {
        throw ModuleException(
          'Cannot activate "$moduleId": dependency "$depId" is not active',
        );
      }
    }

    await module.initialize(services);
    _active[moduleId] = module;
  }

  /// Deactivate a module by ID.
  ///
  /// Calls [FeatureModule.dispose] and removes the module from
  /// the active set. No-op if the module is not active.
  Future<void> deactivateModule(String moduleId) async {
    final module = _active[moduleId];
    if (module == null) {
      return; // Not active, no-op
    }

    await module.dispose();
    _active.remove(moduleId);
  }

  /// Deactivate all currently-active modules.
  ///
  /// Called during sign-out to ensure modules are re-initialized
  /// with the correct tenant on the next sign-in.
  Future<void> deactivateAll() async {
    for (final moduleId in _active.keys.toList()) {
      await deactivateModule(moduleId);
    }
  }

  ///
  /// Returns null if the module is not currently active.
  FeatureModule? getModule(String moduleId) => _active[moduleId];
}
