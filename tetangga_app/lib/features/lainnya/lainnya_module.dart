import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/auth/biometric_service.dart';
import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/modules/feature_module.dart';
import 'package:tetangga_app/core/modules/module_notification_type.dart';
import 'package:tetangga_app/core/modules/module_permission.dart';
import 'package:tetangga_app/features/lainnya/kelola_warga_page.dart';
import 'package:tetangga_app/features/lainnya/kelola_tag_page.dart';
import 'package:tetangga_app/features/lainnya/kelola_role_page.dart';
import 'package:tetangga_app/features/lainnya/notification_preferences_page.dart';
import 'package:tetangga_app/features/laporan_darurat/laporan_darurat_page.dart';
import 'package:tetangga_app/features/pengumuman/bloc/announcement_list_bloc.dart';
import 'package:tetangga_app/features/pengumuman/bloc/read_tracking_bloc.dart';
import 'package:tetangga_app/features/pengumuman/data/announcement_repository.dart';
import 'package:tetangga_app/features/pengumuman/data/read_receipt_repository.dart';
import 'package:tetangga_app/features/pengumuman/ui/announcement_detail_page.dart';
import 'package:tetangga_app/features/pengumuman/ui/announcement_list_page.dart';
import 'package:tetangga_app/features/pengumuman/ui/create_announcement_page.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';
import 'package:tetangga_app/shell/theme/theme_cubit.dart';

/// Lainnya (More) module — profile, settings, community info, logout.
class LainnyaModule implements FeatureModule {
  CoreServices? _services;

  @override
  String get moduleId => 'lainnya';

  @override
  String get displayName => 'Lainnya';

  @override
  String get version => '1.0.0';

  @override
  List<String> get dependencies => [];

  @override
  IconData get icon => Icons.more_horiz_outlined;

  IconData get activeIcon => Icons.more_horiz;

  @override
  String get routePath => '/lainnya';

  @override
  List<ModulePermission> get permissions =>  [];

  @override
  List<ModuleNotificationType> get notificationTypes =>  [];

  @override
  Future<void> initialize(CoreServices services) async {
    _services = services;
  }

  @override
  Widget buildRoot(BuildContext context) {
    return _LainnyaPage(services: _services!);
  }

  @override
  Future<void> dispose() async {
    _services = null;
  }
}

/// Custom painter that draws a row of house silhouettes along the bottom
/// of the cover banner. Used as a decorative pattern in the profile card.
class _HouseSilhouettePainter extends CustomPainter {
  final Color color;

  _HouseSilhouettePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
final paint = Paint()..color = color;
final w = size.width;
final h = size.height;

// Bottom strip height — houses occupy the lower 35% of the cover
final baseY = h * 0.65;

// House generator: roof (triangle) + body (rectangle)
void drawHouse(double x, double houseW, double houseH, double roofH) {
  final bodyLeft = x;
  final bodyTop = baseY - houseH;
  final bodyRight = x + houseW;
  final bodyBottom = h;

  // Body rectangle
  canvas.drawRect(
    Rect.fromLTRB(bodyLeft, bodyTop, bodyRight, bodyBottom),
    paint,
  );

  // Roof (triangle)
  final roofPath = Path()
    ..moveTo(bodyLeft, bodyTop)
    ..lineTo(bodyLeft + houseW / 2, bodyTop - roofH)
    ..lineTo(bodyRight, bodyTop)
    ..close();
  canvas.drawPath(roofPath, paint);
}

// Draw a row of houses with varied sizes across the cover
final houses = [
  {'x': -10.0, 'w': 38.0, 'h': 28.0, 'r': 18.0},
  {'x': 24.0, 'w': 30.0, 'h': 22.0, 'r': 14.0},
  {'x': 50.0, 'w': 44.0, 'h': 32.0, 'r': 20.0},
  {'x': 92.0, 'w': 28.0, 'h': 18.0, 'r': 12.0},
  {'x': 116.0, 'w': 36.0, 'h': 26.0, 'r': 16.0},
  {'x': 150.0, 'w': 32.0, 'h': 24.0, 'r': 15.0},
  {'x': 180.0, 'w': 42.0, 'h': 30.0, 'r': 18.0},
  {'x': 220.0, 'w': 30.0, 'h': 20.0, 'r': 13.0},
  {'x': 246.0, 'w': 38.0, 'h': 28.0, 'r': 17.0},
  {'x': 282.0, 'w': 34.0, 'h': 24.0, 'r': 15.0},
  {'x': 314.0, 'w': 40.0, 'h': 30.0, 'r': 19.0},
  {'x': 352.0, 'w': 28.0, 'h': 22.0, 'r': 14.0},
  {'x': 378.0, 'w': 36.0, 'h': 26.0, 'r': 16.0},
  {'x': 410.0, 'w': 32.0, 'h': 24.0, 'r': 15.0},
];

// Scale houses to fit the actual width
final scale = w / 430.0;
for (final house in houses) {
  drawHouse(
    house['x']! * scale,
    house['w']! * scale,
    house['h']! * scale,
    house['r']! * scale,
  );
}
  }

  @override
  bool shouldRepaint(covariant _HouseSilhouettePainter oldDelegate) {
return oldDelegate.color != color;
  }
}

class _LainnyaPage extends StatefulWidget {
  final CoreServices services;

   _LainnyaPage({required this.services});

  @override
  State<_LainnyaPage> createState() => _LainnyaPageState();
}

class _LainnyaPageState extends State<_LainnyaPage> {
  CoreServices get services => widget.services;
  String _displayName = '';
  String _unit = '';
  String? _avatarUrl;
  String _status = 'active';

  /// Live roles fetched fresh from `user_roles` on screen open. Falls back to
  /// `services.authContext.roles` (cached at login) until the fetch completes.
  /// Without this refresh, role changes made by an admin AFTER the user logged
  /// in would only be reflected after a logout/login cycle, causing the badge
  /// here to disagree with the admin panel.
  List<String> _liveRoles =  [];

  /// Optional pretty display labels per role. Maps `role_name` →
  /// `role_definitions.display_name` (e.g., 'security' → 'Security') so the
  /// badge renders the same way as the admin panel.
  Map<String, String> _roleDisplayNames =  {};

  @override
  void initState() {
    super.initState();
    _displayName = services.authContext.displayName;
    _unit = services.authContext.unit;
    _liveRoles = services.authContext.roles;
    _loadProfile();
    _refreshRoles();
  }

  Future<void> _loadProfile() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client
          .from('profiles')
          .select('display_name, unit_label, avatar_url, status')
          .eq('id', userId)
          .single();
      if (mounted) {
        setState(() {
          _displayName = profile['display_name'] as String? ?? _displayName;
          _unit = profile['unit_label'] as String? ?? _unit;
          _avatarUrl = profile['avatar_url'] as String?;
          _status = profile['status'] as String? ?? 'active';
        });
      }
    } catch (_) {}
  }

  /// Refresh the user's roles from the database so the badge matches what the
  /// admin panel shows. Admin can change a user's role at any time; this
  /// screen pulls live so we don't display a stale cached value.
  Future<void> _refreshRoles() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final tenantId = services.authContext.tenantId;

      final rolesData = await client
          .from('user_roles')
          .select('role_name')
          .eq('user_id', userId)
          .eq('tenant_id', tenantId);

      final roleNames = (rolesData as List)
          .map((r) => (r as Map<String, dynamic>)['role_name'] as String)
          .toList();

      Map<String, String> displayNames = {};
      if (roleNames.isNotEmpty) {
        final defs = await client
            .from('role_definitions')
            .select('role_name, display_name')
            .eq('tenant_id', tenantId)
            .inFilter('role_name', roleNames);
        displayNames = {
          for (final def in (defs as List).cast<Map<String, dynamic>>())
            def['role_name'] as String: def['display_name'] as String,
        };
      }

      if (mounted) {
        setState(() {
          _liveRoles = roleNames;
          _roleDisplayNames = displayNames;
        });
      }
    } catch (_) {
      // Best-effort refresh; fall back to cached `authContext.roles`.
    }
  }

  /// Build the role badge label using the live role list. Prefer the role
  /// definition's `display_name` (e.g., 'Security') so the badge matches
  /// what the admin panel shows. Falls back to the role_name with underscores
  /// replaced and uppercased for any role that lacks a definition row.
  String _formatRoleBadge() {
    if (_liveRoles.isEmpty) return 'WARGA';
    final primary = _liveRoles.first;
    final pretty = _roleDisplayNames[primary];
    if (pretty != null && pretty.isNotEmpty) return pretty.toUpperCase();
    return primary.replaceAll('_', ' ').toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final tenantConfig = services.tenantConfig;
    final isAdmin = services.authContext.hasRole('admin') || services.authContext.hasRole('super_admin');

    return Scaffold(
      
      body: SafeArea(
        child: SingleChildScrollView(
          padding:  EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Profile card
              _staggered(0, _buildProfileCard(context, _displayName, _unit, _avatarUrl, _status, tenantConfig.name)),
               SizedBox(height: 24),
              // Account section
              _staggered(1, _sectionLabel('Akun')),
               SizedBox(height: 8),
              _staggered(4, _buildMenuCard([
                _MenuItem(Icons.person_outline, 'Edit Profil', iconColor: AppColors.primary, onTap: () async {
                  await Navigator.of(context).push(
                    _buildRoute(builder: (_) => _EditProfilePage(services: services)),
                  );
                  _loadProfile(); // Refresh after edit
                }),
                _MenuItem(Icons.lock_outline, 'Ubah Password', iconColor: AppColors.warning, onTap: () {
                  _showChangePasswordSheet(context);
                }),
                _MenuItem(Icons.fingerprint, 'Login Biometrik', iconColor: AppColors.secondaryDark, onTap: () {
                  _showBiometricSettings(context);
                }),
                _MenuItem(Icons.notifications_outlined, 'Notifikasi', iconColor: AppColors.info, onTap: () {
                  Navigator.of(context).push(
                    _buildRoute(builder: (_) =>  NotificationPreferencesPage()),
                  );
                }),
              ])),
               SizedBox(height: 24),
              // Admin section (only for admin/super_admin)
              if (isAdmin) ...[
                _staggered(5, _sectionLabel('Admin')),
                 SizedBox(height: 8),
                _staggered(6, _buildMenuCard([
                  _MenuItem(Icons.people_outline, 'Kelola Warga', iconColor: AppColors.success, onTap: () {
                    Navigator.of(context).push(
                      _buildRoute(builder: (_) =>  KelolaWargaPage()),
                    );
                  }),
                  _MenuItem(Icons.shield_outlined, 'Kelola Role', iconColor: AppColors.primary, onTap: () {
                    Navigator.of(context).push(
                      _buildRoute(builder: (_) =>  KelolaRolePage()),
                    );
                  }),
                  _MenuItem(Icons.tag, 'Kelola Tag', iconColor: AppColors.secondary, onTap: () {
                    Navigator.of(context).push(
                      _buildRoute(builder: (_) =>  KelolaTagPage()),
                    );
                  }),
                ])),
                 SizedBox(height: 24),
              ],
              // Features section
              _staggered(5, _sectionLabel('Fitur')),
               SizedBox(height: 8),
              _staggered(6, _buildMenuCard([
                if (isAdmin && tenantConfig.activeModuleIds.contains('pengumuman'))
                  _MenuItem(Icons.campaign_outlined, 'Pengumuman', iconColor: AppColors.info, onTap: () {
                    Navigator.of(context).push(
                      _buildRoute(builder: (_) => _buildPengumumanPage()),
                    );
                  }),
                if (tenantConfig.activeModuleIds.contains('laporan_darurat'))
                  _MenuItem(Icons.warning_amber, 'Laporan Darurat', iconColor: AppColors.error, onTap: () {
                    final canManageReports = isAdmin || services.authContext.hasRole('security');
                    Navigator.of(context).push(
                      _buildRoute(builder: (_) => LaporanDaruratPage(isAdmin: canManageReports)),
                    );
                  }),
              ])),
               SizedBox(height: 24),
              // App section
              _staggered(7, _sectionLabel('Aplikasi')),
               SizedBox(height: 8),
              _staggered(8, _buildMenuCard([
                _MenuItem(Icons.dark_mode, 'Tampilan', iconColor: AppColors.primary, onTap: () {
                  _showThemePicker(context);
                }),
                _MenuItem(Icons.help_outline, 'Bantuan', iconColor: Theme.of(context).colorScheme.onSurfaceVariant, onTap: () {
                  _showHelpPage(context);
                }),
                _MenuItem(Icons.info_outline, 'Tentang Tetangga', iconColor: AppColors.primary, onTap: () {
                  _showAboutDialog(context);
                }),
              ])),
               SizedBox(height: 24),
              // Logout
              _staggered(9, _buildLogoutButton(context)),
               SizedBox(height: 32),
              // Version
              _staggered(10,  Center(
                child: Text(
                  'Tetangga v1.0.0',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                ),
              )),
               SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 14,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
         SizedBox(width: 8),
        Text(
          label,
          style:  TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }

  /// Staggered fade & slide animation for menu items.
  Widget _staggered(int index, Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 350 + (index * 70)),
      curve: Curves.easeOutCubic,
      builder: (context, value, childWidget) {
        return Transform.translate(
          offset: Offset(0, 14 * (1 - value)),
          child: Opacity(opacity: value, child: childWidget),
        );
      },
      child: child,
    );
  }

  Widget _buildProfileCard(BuildContext context, String name, String unit, String? avatarUrl, String status, String communityName) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = Theme.of(context).colorScheme.surface;
    final onSurfaceColor = Theme.of(context).colorScheme.onSurface;
    final onSurfaceVariant = Theme.of(context).colorScheme.onSurfaceVariant;
    final subtleBorder = onSurfaceColor.withValues(alpha: isDark ? 0.06 : 0.08);

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: subtleBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isDark ? 0.08 : 0.04),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Stack(
              children: [
                Container(
                  height: 110,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: SweepGradient(
                      center: Alignment.topRight,
                      startAngle: 0,
                      endAngle: 3.14 * 2,
                      colors: [
                        Colors.teal.shade300,
                        Colors.blue.shade400,
                        Colors.purple.shade400,
                        Colors.pink.shade300,
                        Colors.orange.shade300,
                        Colors.teal.shade300,
                      ],
                    ),
                  ),
                ),
                Container(
                  height: 110,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.primary.withValues(alpha: 0.35),
                        AppColors.primary.withValues(alpha: 0.05),
                      ],
                    ),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: _HouseSilhouettePainter(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                // Bottom fade gradient — blends the cover into the card surface color below
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 60,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          surfaceColor.withValues(alpha: 0.0),
                          surfaceColor,
                        ],
                        stops: const [0.0, 1.0],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -40),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      colors: [
                        Color(0xFFFF6B6B),
                        Color(0xFFFFD93D),
                        Color(0xFF6BCB77),
                        Color(0xFF4D96FF),
                        Color(0xFF9B59B6),
                        Color(0xFFFF6B6B),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 16,
                        spreadRadius: 2,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: surfaceColor,
                    ),
                    child: ClipOval(
                      child: avatarUrl != null && avatarUrl.isNotEmpty
                          ? Image.network(
                              avatarUrl,
                              width: 80,
                              height: 80,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _avatarFallback(name, size: 80),
                            )
                          : _avatarFallback(name, size: 80),
                    ),
                  ),
                ),
                // Online status dot — green when active, hidden otherwise
                if (status.toLowerCase() == 'active' || status.toLowerCase() == 'aktif')
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF22C55E),
                        border: Border.all(color: surfaceColor, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF22C55E).withValues(alpha: 0.4),
                            blurRadius: 6,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -30),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: onSurfaceColor,
                      letterSpacing: -0.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    communityName.isNotEmpty ? communityName : 'Komunitas',
                    style: TextStyle(
                      fontSize: 12,
                      color: onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -20),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.5 : 0.4),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: subtleBorder, width: 1),
              ),
              child: Row(
                children: [
                  _statItem(
                    label: 'Role',
                    value: _formatRoleBadge(),
                    icon: Icons.shield_outlined,
                    context: context,
                    accentColor: _roleColor(_formatRoleBadge()),
                  ),
                  Container(width: 1, height: 36, color: subtleBorder),
                  _statItem(
                    label: 'Unit',
                    value: unit.isNotEmpty ? unit : '-',
                    icon: Icons.apartment_outlined,
                    context: context,
                    accentColor: AppColors.primary,
                  ),
                  Container(width: 1, height: 36, color: subtleBorder),
                  _statItem(
                    label: 'Status',
                    value: status.isNotEmpty ? status.replaceFirst(status[0], status[0].toUpperCase()) : 'Aktif',
                    icon: Icons.verified_outlined,
                    context: context,
                    accentColor: _statusColor(status),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _statItem({
    required String label,
    required String value,
    required IconData icon,
    required BuildContext context,
    required Color accentColor,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: accentColor.withValues(alpha: 0.85)),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: accentColor,
            ),
            textAlign: TextAlign.center,
            softWrap: true,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
      case 'aktif':
        return AppColors.primary;
      case 'pending':
      case 'inactive':
        return const Color(0xFFF59E0B); // amber
      case 'suspended':
      case 'banned':
      case 'blocked':
        return const Color(0xFFEF4444); // red
      default:
        return AppColors.primary;
    }
  }

  Color _roleColor(String role) {
    final r = role.toLowerCase();
    if (r.contains('admin') || r.contains('super')) {
      return const Color(0xFFA855F7); // purple for admins
    }
    if (r.contains('security') || r.contains('satpam')) {
      return const Color(0xFFEF4444); // red for security
    }
    if (r.contains('treasurer') || r.contains('bendahara')) {
      return const Color(0xFFF59E0B); // amber for treasurer
    }
    if (r.contains('secretary') || r.contains('sekretaris')) {
      return const Color(0xFF3B82F6); // blue for secretary
    }
    return AppColors.primary; // teal default for warga
  }


  Widget _avatarFallback(String name, {double size = 64}) {
    return Container(
      width: size,
      height: size,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w800, color: AppColors.primary),
        ),
      ),
    );
  }

    Widget _buildMenuCard(List<_MenuItem> items) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.surface :  Color(0xFFF8FAFC);
    final borderColor = isDark ? AppColors.border :  Color(0xFFE2E8F0);
    final dividerColor = isDark ? AppColors.divider :  Color(0xFFE2E8F0);
    final textColor = isDark ? Theme.of(context).colorScheme.onSurface :  Color(0xFF1E293B);
    final iconMutedColor = isDark ? Theme.of(context).hintColor :  Color(0xFF94A3B8);
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: items.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          final isLast = index == items.length - 1;

          return GestureDetector(
            onTap: item.onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding:  EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                border: isLast
                    ? null
                    : Border(bottom: BorderSide(color: dividerColor)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: item.iconColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item.icon, size: 20, color: item.iconColor),
                  ),
                   SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 18, color: iconMutedColor),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  /// Push a page with a slide-from-right transition that avoids
  /// material zoom/fade effects which can reveal teal glow artifacts.
  Route<T> _buildRoute<T>({required WidgetBuilder builder}) {
    return PageRouteBuilder<T>(
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final begin = Offset(1.0, 0.0);
        final end = Offset.zero;
        final curve = Curves.easeInOutCubic;
        final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
        final offsetAnimation = animation.drive(tween);
        return SlideTransition(position: offsetAnimation, child: child);
      },
    );
  }

   Widget _buildLogoutButton(BuildContext context) {
    return GestureDetector(
      onTap: () => _handleLogout(context),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding:  EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.error.withValues(alpha: 0.10),
              AppColors.error.withValues(alpha: 0.04),
            ],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child:  Icon(Icons.logout, size: 18, color: AppColors.error),
            ),
             SizedBox(width: 10),
             Text(
              'Keluar dari Akun',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.error,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        title:  Text('Keluar', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        content:  Text(
          'Yakin ingin keluar dari akun?',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child:  Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child:  Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar( SnackBar(
        content: Text('Berhasil keluar'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 1),
      ));
      await Future.delayed( Duration(milliseconds: 500));
      await Supabase.instance.client.auth.signOut();
    }
  }

  void _showChangePasswordSheet(BuildContext context) {
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      shape:  RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor, borderRadius: BorderRadius.circular(2)),
                ),
              ),
               SizedBox(height: 24),
              // Header with icon
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child:  Icon(Icons.lock_outline, size: 22, color: AppColors.warning),
                  ),
                   SizedBox(width: 14),
                   Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ubah Password',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Pastikan password baru Anda aman',
                          style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
               SizedBox(height: 24),
              // Password field
              _buildSheetTextField(
                controller: passwordController,
                label: 'Password Baru',
                icon: Icons.lock_outline,
                iconColor: AppColors.warning,
                obscure: true,
              ),
               SizedBox(height: 14),
              // Confirm password field
              _buildSheetTextField(
                controller: confirmController,
                label: 'Konfirmasi Password',
                icon: Icons.lock_person_outlined,
                iconColor: AppColors.info,
                obscure: true,
              ),
               SizedBox(height: 24),
              // Save button
              GestureDetector(
                onTap: () async {
                  if (passwordController.text.length < 6) {
                    ScaffoldMessenger.of(context).showSnackBar( SnackBar(
                      content: Text('Password minimal 6 karakter'),
                      behavior: SnackBarBehavior.floating,
                    ));
                    return;
                  }
                  if (passwordController.text != confirmController.text) {
                    ScaffoldMessenger.of(context).showSnackBar( SnackBar(
                      content: Text('Password tidak cocok'),
                      behavior: SnackBarBehavior.floating,
                    ));
                    return;
                  }
                  try {
                    await Supabase.instance.client.auth.updateUser(
                      UserAttributes(password: passwordController.text),
                    );
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar( SnackBar(
                        content: Text('Password berhasil diubah'),
                        behavior: SnackBarBehavior.floating,
                      ));
                    }
                  } catch (e) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text('Gagal: $e'),
                        behavior: SnackBarBehavior.floating,
                      ));
                    }
                  }
                },
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child:  Text(
                    'Ubah Password',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSheetTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required Color iconColor,
    bool obscure = false,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      style:  TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 15, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        contentPadding:  EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelText: label,
        labelStyle:  TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
        prefixIcon: Padding(
          padding:  EdgeInsets.symmetric(horizontal: 16),
          child: Icon(icon, size: 22, color: iconColor),
        ),
        prefixIconConstraints:  BoxConstraints(minWidth: 48, minHeight: 48),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:  BorderSide(color: Theme.of(context).dividerColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:  BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
    );
  }

  void _showBiometricSettings(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      shape:  RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _BiometricSettingsSheet(),
    );
  }

  void _showAboutDialog(BuildContext context) {
    Navigator.of(context).push(
      _buildRoute(
        builder: (_) => _AboutPage(),
      ),
    );
  }

  void _showHelpPage(BuildContext context) {
    Navigator.of(context).push(
      _buildRoute(
        builder: (_) => _HelpPage(),
      ),
    );
  }

  void _showThemePicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return SafeArea(
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius:  BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            padding:  EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(color: Theme.of(context).dividerColor, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                 SizedBox(height: 16),
                 Text(
                  'Tampilan',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
                ),
                 SizedBox(height: 4),
                 Text(
                  'Pilih mode tampilan yang nyaman',
                  style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                 SizedBox(height: 16),
                _ThemeOptionTile(
                  icon: Icons.brightness_auto,
                  label: 'Sistem',
                  value: ThemeMode.system,
                ),
                _ThemeOptionTile(
                  icon: Icons.dark_mode,
                  label: 'Gelap',
                  value: ThemeMode.dark,
                ),
                _ThemeOptionTile(
                  icon: Icons.light_mode,
                  label: 'Terang',
                  value: ThemeMode.light,
                ),
                 SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPengumumanPage() {
    final repository = AnnouncementRepository(services.supabase);
    final isAdmin = services.authContext.hasRole('admin') ||
        services.authContext.hasRole('super_admin');

    return BlocProvider(
      create: (_) => AnnouncementListBloc(repository: repository)
        ..add( LoadAnnouncementsEvent()),
      child: Builder(
        builder: (context) => AnnouncementListPage(
          isAdmin: isAdmin,
          onAnnouncementTap: (announcementId) {
            final state = context.read<AnnouncementListBloc>().state;
            if (state is AnnouncementsLoaded) {
              final announcement = state.announcements
                  .where((a) => a.id == announcementId)
                  .firstOrNull;
              if (announcement != null) {
                Navigator.of(context).push(
                  _buildRoute(
                    builder: (_) => BlocProvider(
                      create: (_) => ReadTrackingBloc(
                        repository: ReadReceiptRepository(Supabase.instance.client),
                      ),
                      child: AnnouncementDetailPage(
                        announcement: announcement,
                        isAdmin: isAdmin,
                      ),
                    ),
                  ),
                );
              }
            }
          },
          onCreateTap: () async {
            final result = await Navigator.of(context).push<bool>(
              _buildRoute(builder: (_) =>  CreateAnnouncementPage()),
            );
            if (result == true && context.mounted) {
              context.read<AnnouncementListBloc>().add( RefreshAnnouncementsEvent());
            }
          },
        ),
      ),
    );
  }
}

class _HelpPage extends StatelessWidget {
  final _items =  [
    ('Papan Warga', Icons.forum_outlined, AppColors.info,
     'Buat postingan untuk berbagi info dengan tetangga. '
     'Tap tombol + di halaman utama untuk membuat post baru. '
     'Kamu bisa menambahkan foto (maks 3) dan memilih tag.'),
    ('Pengumuman', Icons.campaign_outlined, AppColors.warning,
     'Pengumuman resmi dari pengurus komunitas. '
     'Pengumuman penting akan muncul dengan notifikasi khusus, '
     'dan darurat dengan prioritas tinggi.'),
    ('Iuran', Icons.payments_outlined, AppColors.success,
     'Lihat status pembayaran iuran kamu. '
     'Admin akan mencatat pembayaran setelah kamu transfer. '
     'Kamu juga bisa lihat transparansi keuangan komunitas.'),
    ('Laporan Darurat', Icons.warning_amber_outlined, AppColors.error,
     'Laporkan kejadian darurat di lingkungan (kebakaran, pencurian, banjir, dll). '
     'Laporan akan langsung diterima oleh pengurus.'),
    ('Marketplace', Icons.storefront_outlined, AppColors.secondary,
     'Jual beli barang antar warga. '
     'Komunikasi dilakukan via WhatsApp langsung dengan penjual.'),
  ];

  Widget _stagger(int index, Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 350 + (index * 60)),
      curve: Curves.easeOutCubic,
      builder: (context, value, childWidget) {
        return Transform.translate(
          offset: Offset(0, 12 * (1 - value)),
          child: Opacity(opacity: value, child: childWidget),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title:  Text('Bantuan', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        leading: IconButton(
          icon: Container(
            padding:  EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child:  Icon(Icons.arrow_back_ios_new, size: 16),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding:  EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        children: [
          ..._items.asMap().entries.map((e) {
            final i = e.key;
            final item = e.value;
            return _stagger(i, Padding(
              padding:  EdgeInsets.only(bottom: 10),
              child: Container(
                padding:  EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: item.$3.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(item.$2, size: 20, color: item.$3),
                    ),
                     SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.$1,
                            style:  TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                           SizedBox(height: 4),
                          Text(
                            item.$4,
                            style:  TextStyle(
                              fontSize: 13,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ));
          }).toList(),
           SizedBox(height: 16),
          _stagger(_items.length, Container(
            padding:  EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.12),
                  AppColors.primary.withValues(alpha: 0.04),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.15)),
            ),
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child:  Icon(Icons.support_agent, size: 24, color: AppColors.primary),
                ),
                 SizedBox(height: 12),
                 Text(
                  'Butuh bantuan lebih?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                 SizedBox(height: 4),
                 Text(
                  'Hubungi pengurus komunitas kamu atau kirim pesan ke admin melalui Papan Warga.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.5),
                ),
              ],
            ),
          )),
           SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _AboutPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title:  Text('Tentang Tetangga', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        leading: IconButton(
          icon: Container(
            padding:  EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child:  Icon(Icons.arrow_back_ios_new, size: 16),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding:  EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            children: [
               SizedBox(height: 16),
              // Logo
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.primary.withValues(alpha: 0.3),
                      AppColors.secondary.withValues(alpha: 0.1),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      blurRadius: 24,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child:  Center(
                  child: Icon(Icons.holiday_village, color: AppColors.primary, size: 48),
                ),
              ),
               SizedBox(height: 24),
               Text(
                'Tetangga',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface),
              ),
               SizedBox(height: 4),
              Container(
                padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child:  Text(
                  'Versi 1.0.0',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
              ),
               SizedBox(height: 8),
               Text(
                'Platform manajemen komunitas untuk warga perumahan, apartemen, dan kampung.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.5),
              ),
               SizedBox(height: 32),
              // Info cards
              _buildAboutCard(
                context: context,
                icon: Icons.people_outline,
                color: AppColors.primary,
                title: 'Komunitas Lebih Dekat',
                description: 'Terhubung dengan tetangga sekitar dalam satu platform.',
              ),
               SizedBox(height: 10),
              _buildAboutCard(
                context: context,
                icon: Icons.shield_outlined,
                color: AppColors.success,
                title: 'Keamanan Bersama',
                description: 'Laporkan kejadian darurat dan pantau lingkungan secara real-time.',
              ),
               SizedBox(height: 10),
              _buildAboutCard(
                context: context,
                icon: Icons.forum_outlined,
                color: AppColors.info,
                title: 'Berbagi Informasi',
                description: 'Pengumuman resmi, forum diskusi, dan transparansi keuangan komunitas.',
              ),
               Spacer(),
               Text(
                '© 2025 Tetangga App. All rights reserved.',
                style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
              ),
               SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAboutCard({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required String title,
    required String description,
  }) {
    return Container(
      padding:  EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
           SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style:  TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface)),
                 SizedBox(height: 2),
                Text(description, style:  TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuItem {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color iconColor;

   _MenuItem(this.icon, this.label, {required this.onTap, this.iconColor = AppColors.primary});
}

class _ThemeOptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final ThemeMode value;

   _ThemeOptionTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final current = context.watch<ThemeCubit>().state;
    final isActive = current == value;

    return GestureDetector(
      onTap: () {
        context.read<ThemeCubit>().setThemeMode(value);
        Navigator.of(context).pop();
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin:  EdgeInsets.only(bottom: 6),
        padding:  EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isActive ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive ? AppColors.primary.withValues(alpha: 0.4)  : Theme.of(context).dividerColor,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: isActive ? AppColors.primary : Theme.of(context).colorScheme.onSurfaceVariant),
             SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                  color: isActive ? AppColors.primary : Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            if (isActive)
               Icon(Icons.check_circle, size: 20, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}

/// Full-page edit profile with photo upload.
class _EditProfilePage extends StatefulWidget {
  final CoreServices services;
   _EditProfilePage({required this.services});

  @override
  State<_EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<_EditProfilePage> {
  late final TextEditingController _nameController;
  late final TextEditingController _unitController;
  final _imagePicker = ImagePicker();
  String? _avatarUrl;
  Uint8List? _newAvatarBytes;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.services.authContext.displayName);
    _unitController = TextEditingController(text: widget.services.authContext.unit);
    _loadCurrentAvatar();
  }

  Future<void> _loadCurrentAvatar() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client
          .from('profiles')
          .select('avatar_url')
          .eq('id', userId)
          .single();
      if (mounted && profile['avatar_url'] != null) {
        setState(() => _avatarUrl = profile['avatar_url'] as String);
      }
    } catch (_) {}
  }

  Future<void> _pickAvatar() async {
    final image = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (image != null) {
      final bytes = await image.readAsBytes();
      setState(() => _newAvatarBytes = bytes);
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;

      String? newAvatarUrl;

      // Upload avatar if changed
      if (_newAvatarBytes != null) {
        final path = 'avatars/$userId.jpg';
        await client.storage.from('post-images').uploadBinary(
          path,
          _newAvatarBytes!,
          fileOptions:  FileOptions(upsert: true, contentType: 'image/jpeg'),
        );
        newAvatarUrl = client.storage.from('post-images').getPublicUrl(path);
      }

      // Update profile
      final updates = <String, dynamic>{
        'display_name': _nameController.text.trim(),
        'unit_label': _unitController.text.trim(),
      };
      if (newAvatarUrl != null) {
        updates['avatar_url'] = newAvatarUrl;
      }

      await client.from('profiles').update(updates).eq('id', userId);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar( SnackBar(
          content: Text('Profil diperbarui. Restart app untuk melihat perubahan.'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gagal: $e'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  Widget _stagger(int index, Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 400 + (index * 80)),
      curve: Curves.easeOutCubic,
      builder: (context, value, childWidget) {
        return Transform.translate(
          offset: Offset(0, 16 * (1 - value)),
          child: Opacity(opacity: value, child: childWidget),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.services.authContext.displayName;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title:  Text(
          'Edit Profil',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        leading: IconButton(
          icon: Container(
            padding:  EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child:  Icon(Icons.arrow_back_ios_new, size: 16),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding:  EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                children: [
                  // Avatar with edit overlay
                  _stagger(0, GestureDetector(
                    onTap: _pickAvatar,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Outer glow ring
                        Container(
                          width: 128,
                          height: 128,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                AppColors.primary.withValues(alpha: 0.3),
                                AppColors.secondary.withValues(alpha: 0.1),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.15),
                                blurRadius: 20,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: Padding(
                            padding:  EdgeInsets.all(4),
                            child: Container(
                              decoration:  BoxDecoration(
                                shape: BoxShape.circle,
                                color: Theme.of(context).colorScheme.surface,
                              ),
                              child: Padding(
                                padding:  EdgeInsets.all(3),
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                    image: _newAvatarBytes != null
                                        ? DecorationImage(
                                            image: MemoryImage(_newAvatarBytes!),
                                            fit: BoxFit.cover,
                                          )
                                        : _avatarUrl != null
                                            ? DecorationImage(
                                                image: NetworkImage(_avatarUrl!),
                                                fit: BoxFit.cover,
                                              )
                                            : null,
                                  ),
                                  child: (_newAvatarBytes == null && _avatarUrl == null)
                                      ? Center(
                                          child: Text(
                                            name.isNotEmpty ? name[0].toUpperCase() : '?',
                                            style:  TextStyle(
                                              fontSize: 40,
                                              fontWeight: FontWeight.w800,
                                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Camera badge
                        Positioned(
                          bottom: 4,
                          right: 4,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              gradient:  LinearGradient(
                                colors: [AppColors.primary, AppColors.secondary],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              shape: BoxShape.circle,
                              border: Border.all(color: Theme.of(context).colorScheme.surface, width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(alpha: 0.3),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                            child:  Icon(Icons.camera_alt, size: 16, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  )),
                   SizedBox(height: 12),
                  _stagger(1, Text(
                    'Tap untuk ganti foto',
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).hintColor.withValues(alpha: 0.7),
                      fontWeight: FontWeight.w500,
                    ),
                  )),
                   SizedBox(height: 32),
                  // Form card
                  _stagger(2, Container(
                    padding:  EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                         Text(
                          'Informasi Profil',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                         SizedBox(height: 16),
                        _buildTextField(
                          controller: _nameController,
                          label: 'Nama Tampilan',
                          hint: 'Masukkan nama lengkap',
                          icon: Icons.person_outline,
                          iconColor: AppColors.primary,
                          index: 3,
                        ),
                         SizedBox(height: 16),
                        _buildTextField(
                          controller: _unitController,
                          label: 'Unit / Alamat',
                          hint: 'Blok A No. 12',
                          icon: Icons.home_outlined,
                          iconColor: AppColors.info,
                          index: 4,
                        ),
                      ],
                    ),
                  )),
                   SizedBox(height: 24),
                ],
              ),
            ),
          ),
          // Bottom save button
          _stagger(5, Padding(
            padding:  EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: GestureDetector(
                onTap: _isSaving ? null : _save,
                child: Container(
                  decoration: BoxDecoration(
                    color: _isSaving ? AppColors.primary.withValues(alpha: 0.5) : AppColors.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: _isSaving
                      ?  SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      :  Text(
                          'Simpan',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required Color iconColor,
    required int index,
  }) {
    return _stagger(index, TextField(
      controller: controller,
      style:  TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 15, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        contentPadding:  EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelText: label,
        labelStyle:  TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
        hintText: hint,
        hintStyle: TextStyle(color: Theme.of(context).hintColor.withValues(alpha: 0.5)),
        prefixIcon: Padding(
          padding:  EdgeInsets.symmetric(horizontal: 16),
          child: Icon(icon, size: 22, color: iconColor),
        ),
        prefixIconConstraints:  BoxConstraints(minWidth: 48, minHeight: 48),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:  BorderSide(color: Theme.of(context).dividerColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:  BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
    ));
  }
}

/// Bottom sheet for biometric login settings.
class _BiometricSettingsSheet extends StatefulWidget {
  @override
  State<_BiometricSettingsSheet> createState() => _BiometricSettingsSheetState();
}

class _BiometricSettingsSheetState extends State<_BiometricSettingsSheet> {
  bool _isEnabled = false;
  bool _isHardwareAvailable = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    final hardwareAvailable = await BiometricService.isHardwareAvailable();
    final enabled = await BiometricService.isAvailable();
    final hasCreds = await BiometricService.hasCredentials();

    if (mounted) {
      setState(() {
        _isHardwareAvailable = hardwareAvailable;
        _isEnabled = enabled && hasCreds;
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      // Enable: verify biometric first
      final authenticated = await BiometricService.authenticate();
      if (!authenticated) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
             SnackBar(content: Text('Verifikasi biometrik gagal'), behavior: SnackBarBehavior.floating),
          );
        }
        return;
      }
      await BiometricService.enable();
      if (mounted) {
        setState(() => _isEnabled = true);
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text('Login biometrik diaktifkan'), behavior: SnackBarBehavior.floating),
        );
      }
    } else {
      // Disable
      await BiometricService.disable();
      if (mounted) {
        setState(() => _isEnabled = false);
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text('Login biometrik dinonaktifkan'), behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding:  EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 36, height: 4,
                decoration: BoxDecoration(color: Theme.of(context).dividerColor, borderRadius: BorderRadius.circular(2)),
              ),
            ),
             SizedBox(height: 20),
             Text(
              'Login Biometrik',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
            ),
             SizedBox(height: 8),
             Text(
              'Gunakan Face ID atau sidik jari untuk masuk lebih cepat tanpa mengetik password.',
              style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.5),
            ),
             SizedBox(height: 24),
            if (_isLoading)
               Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
            else if (!_isHardwareAvailable)
              Container(
                padding:  EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child:  Row(
                  children: [
                    Icon(Icons.info_outline, size: 20, color: Theme.of(context).hintColor),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Perangkat Anda tidak mendukung biometrik (Face ID / Fingerprint).',
                        style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              // Toggle
              Container(
                padding:  EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        color: (_isEnabled ? AppColors.primary : Theme.of(context).hintColor).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.fingerprint,
                        size: 24,
                        color: _isEnabled ? AppColors.primary : Theme.of(context).hintColor,
                      ),
                    ),
                     SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                           Text(
                            'Aktifkan Biometrik',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                          ),
                           SizedBox(height: 2),
                          Text(
                            _isEnabled ? 'Face ID / Fingerprint aktif' : 'Nonaktif',
                            style: TextStyle(fontSize: 12, color: _isEnabled ? AppColors.success : Theme.of(context).hintColor),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _isEnabled,
                      onChanged: _toggleBiometric,
                      activeColor: AppColors.primary,
                    ),
                  ],
                ),
              ),
               SizedBox(height: 16),
              // Info
              Container(
                padding:  EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.15)),
                ),
                child:  Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.shield_outlined, size: 18, color: AppColors.primary),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Kredensial Anda disimpan secara aman di Keychain/Keystore perangkat dan hanya bisa diakses setelah verifikasi biometrik.',
                        style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
             SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
