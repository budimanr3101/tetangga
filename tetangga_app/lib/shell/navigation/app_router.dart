import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:tetangga_app/core/auth/bloc/auth_bloc.dart';
import 'package:tetangga_app/core/modules/feature_module.dart';
import 'package:tetangga_app/core/modules/module_registry.dart';
import 'package:tetangga_app/core/tenant/tenant_config.dart';
import 'package:tetangga_app/features/iuran/ui/payment_finish_page.dart';
import 'package:tetangga_app/shell/navigation/app_shell.dart';

/// Creates the [GoRouter] configuration for the app.
///
/// Uses [StatefulShellRoute.indexedStack] for bottom nav persistence.
/// Auth is handled outside the router (in app.dart's phase system).
/// Routes are built dynamically from active modules in [ModuleRegistry].
GoRouter createAppRouter({
  required AuthBloc authBloc,
  required ModuleRegistry moduleRegistry,
  required TenantConfig tenantConfig,
}) {
  final activeModules = moduleRegistry.activeModules;

  /// Normalizes deep-link URLs:
  /// 1. Strips trailing slashes (GoRouter does not match them).
  /// 2. Converts custom URL scheme tetangga://payment/finish to /payment/finish.
  String? _normalizeLocation(BuildContext _, GoRouterState state) {
    final fullUri = state.uri.toString();
    if (fullUri.startsWith('tetangga:')) {
      final uri = Uri.parse(fullUri);
      final newPath = '/${uri.host}${uri.path}';
      final query = uri.query;
      return query.isNotEmpty ? '$newPath?$query' : newPath;
    }
    final path = state.uri.path;
    if (path.length > 1 && path.endsWith('/')) {
      return path.substring(0, path.length - 1);
    }
    return null;
  }

  return GoRouter(
    redirect: _normalizeLocation,
    initialLocation: activeModules.isNotEmpty
        ? activeModules.first.routePath
        : '/',
    routes: [
      // Payment finish callback (for Midtrans/Va redirects)
      GoRoute(
        path: '/payment/finish',
        builder: (context, state) => const PaymentFinishPage(),
      ),
      // Redirect root to first module
      GoRoute(
        path: '/',
        redirect: (context, state) =>
            activeModules.isNotEmpty ? activeModules.first.routePath : null,
        builder: (context, state) => const Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.info_outline, size: 48, color: Colors.grey),
                SizedBox(height: 12),
                Text(
                  'Tidak ada modul aktif',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 4),
                Text(
                  'Hubungi admin untuk mengaktifkan modul',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      ),
      // Main shell with bottom navigation
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(
            navigationShell: navigationShell,
            moduleRegistry: moduleRegistry,
            tenantConfig: tenantConfig,
          );
        },
        branches: _buildBranches(activeModules, tenantConfig),
      ),
    ],
    errorBuilder: (context, state) =>
        _ErrorPage(error: state.error?.toString()),
  );
}

/// Build navigation branches from active modules.
///
/// Each module gets its own branch with its route path and root widget.
/// If modules exceed max nav items, overflow modules are grouped
/// under the "Lainnya" branch.
List<StatefulShellBranch> _buildBranches(
  List<FeatureModule> activeModules,
  TenantConfig tenantConfig,
) {
  if (activeModules.isEmpty) {
    // Fallback: single empty branch
    return [
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const _EmptyHomePlaceholder(),
          ),
        ],
      ),
    ];
  }

  final maxDirect = maxBottomNavItems - 1;

  if (activeModules.length <= maxBottomNavItems) {
    // All modules fit directly in the nav
    return activeModules.map((module) {
      return StatefulShellBranch(
        routes: [
          GoRoute(
            path: module.routePath,
            builder: (context, state) =>
                _TransparentRoot(child: module.buildRoot(context)),
          ),
        ],
      );
    }).toList();
  }

  // More modules than slots: direct modules + overflow
  final directModules = activeModules.take(maxDirect).toList();
  final overflowModules = activeModules.skip(maxDirect).toList();

  final branches = directModules.map((module) {
    return StatefulShellBranch(
      routes: [
        GoRoute(
          path: module.routePath,
          builder: (context, state) =>
              _TransparentRoot(child: module.buildRoot(context)),
        ),
      ],
    );
  }).toList();

  // Overflow branch with sub-routes for each overflow module
  branches.add(
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: '/lainnya',
          builder: (context, state) =>
              _TransparentRoot(child: _OverflowPage(modules: overflowModules)),
          routes: overflowModules.map((module) {
            // Strip leading slash for sub-route
            final subPath = module.routePath.replaceFirst('/', '');
            return GoRoute(
              path: subPath,
              builder: (context, state) =>
                  _TransparentRoot(child: module.buildRoot(context)),
            );
          }).toList(),
        ),
      ],
    ),
  );

  return branches;
}

/// Wraps a tab-root page so its [Scaffold] background is transparent, letting
/// the shell-level ambient gradient show through.
///
/// This is applied ONLY to branch-root pages (the pages reachable directly via
/// the bottom navigation). Detail pages pushed via `Navigator.push` are
/// separate routes in the branch's navigator and do NOT inherit this Theme, so
/// they keep the solid theme background — avoiding transition "ghosting".
class _TransparentRoot extends StatelessWidget {
  final Widget child;

  const _TransparentRoot({required this.child});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(
        context,
      ).copyWith(scaffoldBackgroundColor: Colors.transparent),
      child: child,
    );
  }
}

/// Placeholder for empty home when no modules are active.
class _EmptyHomePlaceholder extends StatelessWidget {
  const _EmptyHomePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.widgets_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              'Belum ada modul aktif',
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'Hubungi admin untuk mengaktifkan fitur.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// Overflow page showing additional modules not in the bottom nav.
class _OverflowPage extends StatelessWidget {
  final List<FeatureModule> modules;

  const _OverflowPage({required this.modules});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Lainnya')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: modules.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final module = modules[index];
          return Card(
            child: ListTile(
              leading: Icon(module.icon, color: theme.colorScheme.primary),
              title: Text(module.displayName),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                context.go('/lainnya${module.routePath}');
              },
            ),
          );
        },
      ),
    );
  }
}

/// Error page for unknown routes.
class _ErrorPage extends StatelessWidget {
  final String? error;

  const _ErrorPage({this.error});

  @override
  Widget build(BuildContext context) {
    return HeroMode(
      enabled: false,
      child: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 48,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 16),
                Text(
                  'Halaman tidak ditemukan',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  error ?? 'Halaman yang Anda cari tidak tersedia.',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => context.go('/'),
                  child: const Text('Kembali ke Beranda'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
