import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent, Supabase;

import 'package:tetangga_app/app_initializer.dart';
import 'package:tetangga_app/core/auth/auth_session.dart';
import 'package:tetangga_app/core/auth/bloc/auth_bloc.dart';
import 'package:tetangga_app/core/auth/bloc/auth_state.dart';
import 'package:tetangga_app/core/auth/check_phone_service.dart';
import 'package:tetangga_app/core/auth/claim_account_service.dart';
import 'package:tetangga_app/core/events/app_event.dart';
import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/modules/module_registry.dart';
import 'package:tetangga_app/core/tenant/tenant_config.dart';
import 'package:tetangga_app/shell/auth/login_page.dart';
import 'package:tetangga_app/shell/navigation/app_router.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';
import 'package:tetangga_app/shell/theme/theme_cubit.dart';

/// Production entry point for the Tetangga App.
///
/// The actual `main()` is in `lib/main.dart` which imports this file
/// for the [TetanggaProductionApp] widget.

/// The production app widget.
///
/// Manages the full lifecycle: auth → tenant config → module activation → routing.
class TetanggaProductionApp extends StatefulWidget {
  final AppInitializer initializer;
  final AuthSession? initialSession;

  const TetanggaProductionApp({
    super.key,
    required this.initializer,
    this.initialSession,
  });

  @override
  State<TetanggaProductionApp> createState() => _TetanggaProductionAppState();
}

class _TetanggaProductionAppState extends State<TetanggaProductionApp> {
  late final AuthBloc _authBloc;
  late final ModuleRegistry _moduleRegistry;

  CoreServices? _coreServices;
  TenantConfig? _tenantConfig;
  GoRouter? _router;
  StreamSubscription? _authSubscription;
  StreamSubscription? _tenantConfigSubscription;

  /// Tracks the overall app state.
  _AppPhase _phase = _AppPhase.loading;

  @override
  void initState() {
    super.initState();

    _authBloc = AuthBloc(
      authService: widget.initializer.authService,
      checkPhoneService: CheckPhoneService(widget.initializer.supabaseClient),
      claimAccountService: ClaimAccountService(widget.initializer.supabaseClient),
      supabaseClient: widget.initializer.supabaseClient,
    );
    _moduleRegistry = widget.initializer.buildModuleRegistry();

    // Listen for sign-out events from Supabase
    _listenAuthChanges();

    if (widget.initialSession != null) {
      _initializeWithSession(widget.initialSession!);
    } else {
      // No existing session — show login
      setState(() => _phase = _AppPhase.unauthenticated);
    }
  }

  void _listenAuthChanges() {
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedOut) {
        if (mounted) {
          _coreServices?.eventBus.dispose();
          _coreServices = null;
          _tenantConfig = null;
          _router = null;
          _moduleRegistry.deactivateAll();
          setState(() => _phase = _AppPhase.unauthenticated);
        }
      }
    });
  }

  Future<void> _initializeWithSession(AuthSession session) async {
    try {
      final coreServices = await widget.initializer.buildCoreServices(session)
          .timeout(const Duration(seconds: 10), onTimeout: () {
        throw TimeoutException('Gagal memuat konfigurasi komunitas');
      });
      final tenantConfig = coreServices.tenantConfig;

      // Activate modules based on tenant config (skip unregistered ones)
      for (final moduleId in tenantConfig.activeModuleIds) {
        try {
          await _moduleRegistry.activateModule(moduleId, coreServices);
        } catch (_) {
          // Module not in registry — skip (e.g., laporan_darurat accessed via Lainnya)
        }
      }
      // Always activate 'lainnya' (admin/settings menu) regardless of config
      try {
        await _moduleRegistry.activateModule('lainnya', coreServices);
      } catch (_) {}

      _router = createAppRouter(
        authBloc: _authBloc,
        moduleRegistry: _moduleRegistry,
        tenantConfig: tenantConfig,
      );

      // Listen for tenant config changes via realtime
      _tenantConfigSubscription?.cancel();
      _tenantConfigSubscription = coreServices.eventBus
          .on<TenantConfigChangedEvent>((_) => _reloadTenantConfig());

      if (mounted) {
        setState(() {
          _coreServices = coreServices;
          _tenantConfig = tenantConfig;
          _phase = _AppPhase.ready;
        });
      }
    } catch (e) {
      // If initialization fails (e.g., network error), show login
      debugPrint('Init failed: $e');
      if (mounted) {
        setState(() => _phase = _AppPhase.unauthenticated);
      }
    }
  }

  /// Reload tenant config from Supabase when it changes via realtime.
  Future<void> _reloadTenantConfig() async {
    if (_coreServices == null || _tenantConfig == null) return;

    try {
      final tenantRepository = widget.initializer.supabaseClient;
      final response = await tenantRepository
          .from('tenants')
          .select()
          .eq('id', _tenantConfig!.id)
          .single();

      final newConfig = TenantConfig.fromJson(response);

      if (mounted && newConfig != _tenantConfig) {
        setState(() {
          _tenantConfig = newConfig;
        });
      }
    } catch (e) {
      debugPrint('Failed to reload tenant config: $e');
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _tenantConfigSubscription?.cancel();
    _authBloc.close();
    _coreServices?.eventBus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _authBloc),
        BlocProvider(create: (_) => ThemeCubit()),
      ],
      child: _buildForPhase(),
    );
  }

  Widget _buildForPhase() {
    return BlocBuilder<ThemeCubit, ThemeMode>(
      builder: (context, themeMode) {
        switch (_phase) {
          case _AppPhase.loading:
            return _SplashApp(themeMode: themeMode);

          case _AppPhase.unauthenticated:
            return MaterialApp(
              title: 'Tetangga',
              debugShowCheckedModeBanner: false,
              themeMode: themeMode,
              theme: AppTheme.buildLight(),
              darkTheme: AppTheme.buildDark(),
              home: BlocProvider.value(
                value: _authBloc,
                child: BlocListener<AuthBloc, AuthState>(
                  listener: (context, state) {
                    if (state is AuthAuthenticated) {
                      _initializeWithSession(state.session);
                      setState(() => _phase = _AppPhase.loading);
                    } else if (state is AuthPending) {
                      _initializeWithSession(state.session);
                      setState(() => _phase = _AppPhase.loading);
                    }
                  },
                  child: const LoginPage(),
                ),
              ),
            );

          case _AppPhase.ready:
            return MaterialApp.router(
              title: _tenantConfig?.name ?? 'Tetangga',
              debugShowCheckedModeBanner: false,
              themeMode: themeMode,
              theme: AppTheme.buildLight(branding: _tenantConfig?.branding),
              darkTheme: AppTheme.buildDark(branding: _tenantConfig?.branding),
              routerConfig: _router!,
            );
        }
      },
    );
  }
}

enum _AppPhase { loading, unauthenticated, ready }

/// Splash screen shown during app initialization.
class _SplashApp extends StatelessWidget {
  final ThemeMode themeMode;

  const _SplashApp({required this.themeMode});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.buildLight(),
      darkTheme: AppTheme.buildDark(),
      home: Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.holiday_village,
                  size: 32,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Tetangga',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 16),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
