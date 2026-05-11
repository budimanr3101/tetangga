import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:tetangga_app/app_initializer.dart';
import 'package:tetangga_app/core/auth/auth_session.dart';
import 'package:tetangga_app/app.dart';

/// Tetangga App — Production Mode
///
/// Connects to real Supabase database with full UI shell.
/// Run demo mode with: flutter run -t lib/main_demo.dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  final initializer = AppInitializer();
  final AuthSession? existingSession = await initializer.initialize();

  runApp(
    TetanggaProductionApp(
      initializer: initializer,
      initialSession: existingSession,
    ),
  );
}
