import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cubit that manages the app's theme mode (dark, light, or system).
///
/// Loads the saved preference on creation and persists changes via
/// [SharedPreferences].
class ThemeCubit extends Cubit<ThemeMode> {
  static const _prefsKey = 'app_theme_mode';

  ThemeCubit() : super(ThemeMode.system) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved != null) {
        final mode = ThemeMode.values.firstWhere(
          (v) => v.name == saved,
          orElse: () => ThemeMode.system,
        );
        emit(mode);
      }
    } catch (_) {
      // Fail silently — system default is acceptable
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == state) return;
    emit(mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, mode.name);
    } catch (_) {
      // Persistence failure is non-critical
    }
  }
}
