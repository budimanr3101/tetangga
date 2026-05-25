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
  List<ModulePermission> get permissions => const [];

  @override
  List<ModuleNotificationType> get notificationTypes => const [];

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

class _LainnyaPage extends StatefulWidget {
  final CoreServices services;

  const _LainnyaPage({required this.services});

  @override
  State<_LainnyaPage> createState() => _LainnyaPageState();
}

class _LainnyaPageState extends State<_LainnyaPage> {
  CoreServices get services => widget.services;
  String _displayName = '';
  String _unit = '';
  String? _avatarUrl;

  /// Live roles fetched fresh from `user_roles` on screen open. Falls back to
  /// `services.authContext.roles` (cached at login) until the fetch completes.
  /// Without this refresh, role changes made by an admin AFTER the user logged
  /// in would only be reflected after a logout/login cycle, causing the badge
  /// here to disagree with the admin panel.
  List<String> _liveRoles = const [];

  /// Optional pretty display labels per role. Maps `role_name` →
  /// `role_definitions.display_name` (e.g., 'security' → 'Security') so the
  /// badge renders the same way as the admin panel.
  Map<String, String> _roleDisplayNames = const {};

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
          .select('display_name, unit_label, avatar_url')
          .eq('id', userId)
          .single();
      if (mounted) {
        setState(() {
          _displayName = profile['display_name'] as String? ?? _displayName;
          _unit = profile['unit_label'] as String? ?? _unit;
          _avatarUrl = profile['avatar_url'] as String?;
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
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              // Profile card
              _buildProfileCard(context, _displayName, _unit, _avatarUrl),
              const SizedBox(height: 24),
              // Community info section
              _sectionLabel('Komunitas'),
              const SizedBox(height: 8),
              _buildCommunityCard(tenantConfig.name, tenantConfig.inviteCode),
              const SizedBox(height: 24),
              // Account section
              _sectionLabel('Akun'),
              const SizedBox(height: 8),
              _buildMenuCard([
                _MenuItem(Icons.person_outline, 'Edit Profil', onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => _EditProfilePage(services: services)),
                  );
                  _loadProfile(); // Refresh after edit
                }),
                _MenuItem(Icons.lock_outline, 'Ubah Password', onTap: () {
                  _showChangePasswordSheet(context);
                }),
                _MenuItem(Icons.fingerprint, 'Login Biometrik', onTap: () {
                  _showBiometricSettings(context);
                }),
                _MenuItem(Icons.notifications_outlined, 'Notifikasi', onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const NotificationPreferencesPage()),
                  );
                }),
              ]),
              const SizedBox(height: 24),
              // Admin section (only for admin/super_admin)
              if (isAdmin) ...[
                _sectionLabel('Admin'),
                const SizedBox(height: 8),
                _buildMenuCard([
                  _MenuItem(Icons.people_outline, 'Kelola Warga', onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const KelolaWargaPage()),
                  );
                }),
                  _MenuItem(Icons.shield_outlined, 'Kelola Role', onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const KelolaRolePage()),
                  );
                }),
                  _MenuItem(Icons.tag, 'Kelola Tag', onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const KelolaTagPage()),
                  );
                }),
                ]),
                const SizedBox(height: 24),
              ],
              // Features section
              _sectionLabel('Fitur'),
              const SizedBox(height: 8),
              _buildMenuCard([
                if (isAdmin && tenantConfig.activeModuleIds.contains('pengumuman'))
                  _MenuItem(Icons.campaign_outlined, 'Pengumuman', onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => _buildPengumumanPage()),
                    );
                  }),
                if (tenantConfig.activeModuleIds.contains('laporan_darurat'))
                  _MenuItem(Icons.warning_amber, 'Laporan Darurat', onTap: () {
                    final canManageReports = isAdmin || services.authContext.hasRole('security');
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => LaporanDaruratPage(isAdmin: canManageReports)),
                    );
                  }),
              ]),
              const SizedBox(height: 24),
              // App section
              _sectionLabel('Aplikasi'),
              const SizedBox(height: 8),
              _buildMenuCard([
                _MenuItem(Icons.help_outline, 'Bantuan', onTap: () {
                  _showHelpPage(context);
                }),
                _MenuItem(Icons.info_outline, 'Tentang Tetangga', onTap: () {
                  _showAboutDialog(context);
                }),
              ]),
              const SizedBox(height: 24),
              // Logout
              _buildLogoutButton(context),
              const SizedBox(height: 32),
              // Version
              const Center(
                child: Text(
                  'Tetangga v1.0.0',
                  style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
        letterSpacing: 0.3,
      ),
    );
  }

  Widget _buildProfileCard(BuildContext context, String name, String unit, String? avatarUrl) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary.withValues(alpha: 0.15),
            AppColors.primary.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          // Avatar with border ring
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.primary, width: 2),
            ),
            child: ClipOval(
              child: avatarUrl != null && avatarUrl.isNotEmpty
                  ? Image.network(
                      avatarUrl,
                      width: 60,
                      height: 60,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 60,
                        height: 60,
                        color: AppColors.surfaceVariant,
                        child: Center(
                          child: Text(
                            name.isNotEmpty ? name[0].toUpperCase() : '?',
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.primary),
                          ),
                        ),
                      ),
                    )
                  : Container(
                      width: 60,
                      height: 60,
                      color: AppColors.surfaceVariant,
                      child: Center(
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : '?',
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.primary),
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 14, color: AppColors.primary),
                    const SizedBox(width: 4),
                    Text(
                      unit.isNotEmpty ? unit : 'Warga',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _formatRoleBadge(),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommunityCard(String communityName, String inviteCode) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.holiday_village, size: 18, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      communityName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Cluster',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (inviteCode.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(8),
              ),
              child: GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: inviteCode));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Kode disalin!'),
                    behavior: SnackBarBehavior.floating,
                    duration: Duration(seconds: 1),
                  ));
                },
                behavior: HitTestBehavior.opaque,
                child: Row(
                  children: [
                    const Icon(Icons.vpn_key_outlined, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 8),
                    const Text(
                      'Kode Undangan: ',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    Text(
                      inviteCode,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        letterSpacing: 1,
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.copy, size: 14, color: AppColors.textTertiary),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMenuCard(List<_MenuItem> items) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                border: isLast
                    ? null
                    : const Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: Row(
                children: [
                  Icon(item.icon, size: 20, color: AppColors.textSecondary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return GestureDetector(
      onTap: () => _handleLogout(context),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.logout, size: 18, color: AppColors.error),
            SizedBox(width: 8),
            Text(
              'Keluar dari Akun',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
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
        backgroundColor: AppColors.surface,
        title: const Text('Keluar', style: TextStyle(color: AppColors.textPrimary)),
        content: const Text(
          'Yakin ingin keluar dari akun?',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Berhasil keluar'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 1),
      ));
      await Future.delayed(const Duration(milliseconds: 500));
      await Supabase.instance.client.auth.signOut();
    }
  }

  void _showChangePasswordSheet(BuildContext context) {
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36, height: 4,
                  decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Ubah Password', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(height: 16),
              TextField(
                controller: passwordController,
                obscureText: true,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: const InputDecoration(labelText: 'Password Baru', prefixIcon: Icon(Icons.lock_outline, size: 20)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmController,
                obscureText: true,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: const InputDecoration(labelText: 'Konfirmasi Password', prefixIcon: Icon(Icons.lock_outline, size: 20)),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () async {
                  if (passwordController.text.length < 6) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Password minimal 6 karakter'),
                      behavior: SnackBarBehavior.floating,
                    ));
                    return;
                  }
                  if (passwordController.text != confirmController.text) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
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
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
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
                child: const Text('Ubah Password'),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showBiometricSettings(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _BiometricSettingsSheet(),
    );
  }

  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.holiday_village, color: AppColors.primary, size: 24),
            SizedBox(width: 8),
            Text('Tetangga', style: TextStyle(color: AppColors.textPrimary)),
          ],
        ),
        content: const Text(
          'Platform manajemen komunitas untuk warga perumahan, apartemen, dan kampung.\n\nVersi 1.0.0\n© 2025 Tetangga App',
          style: TextStyle(color: AppColors.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _showHelpPage(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Bantuan')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _helpSection(
                'Papan Warga',
                'Buat postingan untuk berbagi info dengan tetangga. '
                    'Tap tombol + di halaman utama untuk membuat post baru. '
                    'Kamu bisa menambahkan foto (maks 3) dan memilih tag.',
              ),
              _helpSection(
                'Pengumuman',
                'Pengumuman resmi dari pengurus komunitas. '
                    'Pengumuman penting akan muncul dengan warna kuning, '
                    'dan darurat dengan warna merah.',
              ),
              _helpSection(
                'Iuran',
                'Lihat status pembayaran iuran kamu. '
                    'Admin akan mencatat pembayaran setelah kamu transfer. '
                    'Kamu juga bisa lihat transparansi keuangan komunitas.',
              ),
              _helpSection(
                'Laporan Darurat',
                'Laporkan kejadian darurat di lingkungan (kebakaran, pencurian, banjir, dll). '
                    'Laporan akan langsung diterima oleh pengurus.',
              ),
              _helpSection(
                'Marketplace',
                'Jual beli barang antar warga. '
                    'Komunikasi dilakukan via WhatsApp langsung dengan penjual.',
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.support_agent, size: 32, color: AppColors.primary),
                    SizedBox(height: 8),
                    Text(
                      'Butuh bantuan lebih?',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Hubungi pengurus komunitas kamu atau kirim pesan ke admin melalui Papan Warga.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _helpSection(String title, String description) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPengumumanPage() {
    final repository = AnnouncementRepository(services.supabase);
    final isAdmin = services.authContext.hasRole('admin') ||
        services.authContext.hasRole('super_admin');

    return BlocProvider(
      create: (_) => AnnouncementListBloc(repository: repository)
        ..add(const LoadAnnouncementsEvent()),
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
                  MaterialPageRoute(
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
              MaterialPageRoute(builder: (_) => const CreateAnnouncementPage()),
            );
            if (result == true && context.mounted) {
              context.read<AnnouncementListBloc>().add(const RefreshAnnouncementsEvent());
            }
          },
        ),
      ),
    );
  }
}

class _MenuItem {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MenuItem(this.icon, this.label, {required this.onTap});
}

/// Full-page edit profile with photo upload.
class _EditProfilePage extends StatefulWidget {
  final CoreServices services;
  const _EditProfilePage({required this.services});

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
          fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'),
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
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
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

  @override
  Widget build(BuildContext context) {
    final name = widget.services.authContext.displayName;

    return Scaffold(
      
      appBar: AppBar(
        title: const Text('Edit Profil'),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  // Avatar with edit overlay
                  GestureDetector(
                    onTap: _pickAvatar,
                    child: Stack(
                      children: [
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.surfaceVariant,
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
                                    style: const TextStyle(
                                      fontSize: 36,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.background, width: 2),
                            ),
                            child: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Tap untuk ganti foto',
                    style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
                  ),
                  const SizedBox(height: 32),
                  // Name field
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
                    decoration: const InputDecoration(
                      labelText: 'Nama Tampilan',
                      prefixIcon: Icon(Icons.person_outline, size: 20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Unit field
                  TextField(
                    controller: _unitController,
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
                    decoration: const InputDecoration(
                      labelText: 'Unit / Alamat',
                      hintText: 'Blok A No. 12',
                      prefixIcon: Icon(Icons.home_outlined, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Bottom save button
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Simpan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
    );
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
            const SnackBar(content: Text('Verifikasi biometrik gagal'), behavior: SnackBarBehavior.floating),
          );
        }
        return;
      }
      await BiometricService.enable();
      if (mounted) {
        setState(() => _isEnabled = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Login biometrik diaktifkan'), behavior: SnackBarBehavior.floating),
        );
      }
    } else {
      // Disable
      await BiometricService.disable();
      if (mounted) {
        setState(() => _isEnabled = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Login biometrik dinonaktifkan'), behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 36, height: 4,
                decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Login Biometrik',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 8),
            const Text(
              'Gunakan Face ID atau sidik jari untuk masuk lebih cepat tanpa mengetik password.',
              style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.5),
            ),
            const SizedBox(height: 24),
            if (_isLoading)
              const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
            else if (!_isHardwareAvailable)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, size: 20, color: AppColors.textTertiary),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Perangkat Anda tidak mendukung biometrik (Face ID / Fingerprint).',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              // Toggle
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        color: (_isEnabled ? AppColors.primary : AppColors.textTertiary).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.fingerprint,
                        size: 24,
                        color: _isEnabled ? AppColors.primary : AppColors.textTertiary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Aktifkan Biometrik',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _isEnabled ? 'Face ID / Fingerprint aktif' : 'Nonaktif',
                            style: TextStyle(fontSize: 12, color: _isEnabled ? AppColors.success : AppColors.textTertiary),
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
              const SizedBox(height: 16),
              // Info
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.15)),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.shield_outlined, size: 18, color: AppColors.primary),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Kredensial Anda disimpan secara aman di Keychain/Keystore perangkat dan hanya bisa diakses setelah verifikasi biometrik.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
