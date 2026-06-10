import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Admin page for managing role definitions.
///
/// View all roles, their permissions, add custom roles.
class KelolaRolePage extends StatefulWidget {
  const KelolaRolePage({super.key});

  @override
  State<KelolaRolePage> createState() => _KelolaRolePageState();
}

class _KelolaRolePageState extends State<KelolaRolePage> {
  List<Map<String, dynamic>> _roles = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRoles();
  }

  Future<void> _loadRoles() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();

      final response = await client
          .from('role_definitions')
          .select()
          .eq('tenant_id', profile['tenant_id'])
          .order('role_name', ascending: true);

      if (mounted) {
        setState(() {
          _roles = List<Map<String, dynamic>>.from(response);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _addRole() async {
    final nameController = TextEditingController();
    final displayNameController = TextEditingController();

    final result = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _AddRoleSheet(
        nameController: nameController,
        displayNameController: displayNameController,
      ),
    );

    if (result == true && nameController.text.trim().isNotEmpty) {
      try {
        final client = Supabase.instance.client;
        final userId = client.auth.currentUser!.id;
        final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();

        await client.from('role_definitions').insert({
          'tenant_id': profile['tenant_id'],
          'role_name': nameController.text.trim().toLowerCase().replaceAll(' ', '_'),
          'display_name': displayNameController.text.trim().isNotEmpty ? displayNameController.text.trim() : nameController.text.trim(),
          'permissions': <String>[],
          'is_system': false,
        });

        await _loadRoles();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Role ditambahkan'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
            backgroundColor: AppColors.surface,
            duration: Duration(seconds: 1),
          ));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Gagal: \$e'),
            behavior: SnackBarBehavior.floating,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
            backgroundColor: AppColors.surface,
          ));
        }
      }
    }
  }

  Future<void> _deleteRole(String roleId, String roleName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus Role?', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
        content: Text('Role "\$roleName" akan dihapus.', style: const TextStyle(color: AppColors.textSecondary)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await Supabase.instance.client.from('role_definitions').delete().eq('id', roleId);
        await _loadRoles();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Gagal: \$e'),
            behavior: SnackBarBehavior.floating,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
            backgroundColor: AppColors.surface,
          ));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _roles.length;
    final custom = _roles.where((r) => (r['is_system'] as bool? ?? false) == false).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Kelola Role',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: 0.2),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary))
          : RefreshIndicator(
              onRefresh: _loadRoles,
              color: AppColors.primary,
              backgroundColor: AppColors.surface,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Stats
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Row(
                        children: [
                          _statCard(total.toString(), 'Total Role', AppColors.primary),
                          const SizedBox(width: 10),
                          _statCard(custom.toString(), 'Custom', AppColors.secondary),
                        ],
                      ),
                    ),
                  ),
                  // Add button
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _addRole,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Tambah Role', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                  // List
                  if (_roles.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.shield_outlined, size: 48, color: AppColors.textTertiary),
                              SizedBox(height: 12),
                              Text('Belum ada role', style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (ctx, i) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                          child: _buildRoleCard(_roles[i]),
                        ),
                        childCount: _roles.length,
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
    );
  }

  Widget _statCard(String value, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.textTertiary)),
          ],
        ),
      ),
    );
  }

  Widget _buildRoleCard(Map<String, dynamic> role) {
    final roleName = role['role_name'] as String;
    final displayName = role['display_name'] as String;
    final permissions = List<String>.from(role['permissions'] ?? []);
    final isSystem = role['is_system'] as bool? ?? false;
    final roleId = role['id'] as String;

    final roleColor = _roleColor(roleName);

    return GestureDetector(
      onTap: () => _editPermissions(roleId, roleName, displayName, permissions),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: roleColor.withValues(alpha: 0.12),
                    border: Border.all(color: roleColor.withValues(alpha: 0.3), width: 1.5),
                  ),
                  child: Center(
                    child: Icon(Icons.shield_outlined, size: 18, color: roleColor),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(displayName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                      Text(roleName, style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
                    ],
                  ),
                ),
                if (isSystem)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text('Sistem', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.primary)),
                  ),
                if (!isSystem)
                  GestureDetector(
                    onTap: () => _deleteRole(roleId, roleName),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.delete_outline, size: 18, color: AppColors.error),
                    ),
                  ),
              ],
            ),
            if (permissions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: permissions.map((p) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: roleColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: roleColor.withValues(alpha: 0.2)),
                  ),
                  child: Text(
                    p,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: roleColor),
                  ),
                )).toList(),
              ),
            ] else ...[
              const SizedBox(height: 6),
              const Text('Tap untuk set permissions', style: TextStyle(fontSize: 12, color: AppColors.textTertiary, fontStyle: FontStyle.italic)),
            ],
          ],
        ),
      ),
    );
  }

  Color _roleColor(String role) {
    return switch (role) {
      'super_admin' => AppColors.primary,
      'admin' => Colors.orange,
      'resident' => AppColors.success,
      'security' => Colors.blue,
      _ => AppColors.textSecondary,
    };
  }

  void _editPermissions(String roleId, String roleName, String displayName, List<String> currentPermissions) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _EditPermissionsPage(
          roleId: roleId,
          roleName: roleName,
          displayName: displayName,
          currentPermissions: currentPermissions,
          onSaved: _loadRoles,
        ),
      ),
    );
  }
}

/// ─── Add Role BottomSheet ──────────────────────────────────────────────────

class _AddRoleSheet extends StatefulWidget {
  final TextEditingController nameController;
  final TextEditingController displayNameController;

  const _AddRoleSheet({required this.nameController, required this.displayNameController});

  @override
  State<_AddRoleSheet> createState() => _AddRoleSheetState();
}

class _AddRoleSheetState extends State<_AddRoleSheet> {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        top: 20,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Tambah Role',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            const Text(
              'Buat role kustom untuk komunitas Anda.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: widget.displayNameController,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: _sheetInputDecoration('Nama Tampilan', 'Ketua RT'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: widget.nameController,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: _sheetInputDecoration('ID Role', 'ketua_rt (huruf kecil, tanpa spasi)'),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Tambah', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Batal', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _sheetInputDecoration(String label, String hint) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
      hintStyle: const TextStyle(color: AppColors.textTertiary, fontSize: 14),
      filled: true,
      fillColor: AppColors.background.withValues(alpha: 0.6),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }
}

/// ─── Edit Permissions Page ─────────────────────────────────────────────────

class _EditPermissionsPage extends StatefulWidget {
  final String roleId;
  final String roleName;
  final String displayName;
  final List<String> currentPermissions;
  final VoidCallback onSaved;

  const _EditPermissionsPage({
    required this.roleId,
    required this.roleName,
    required this.displayName,
    required this.currentPermissions,
    required this.onSaved,
  });

  @override
  State<_EditPermissionsPage> createState() => _EditPermissionsPageState();
}

class _EditPermissionsPageState extends State<_EditPermissionsPage> {
  late Set<String> _selected;
  bool _isSaving = false;

  static const _allPermissions = [
    ('manage_tenant', 'Kelola Tenant', 'Mengubah pengaturan komunitas'),
    ('manage_roles', 'Kelola Role', 'Membuat dan menghapus role'),
    ('manage_residents', 'Kelola Warga', 'Approve, suspend, ubah role warga'),
    ('manage_modules', 'Kelola Modul', 'Aktifkan/nonaktifkan modul'),
    ('create_post', 'Buat Postingan', 'Posting di Papan Warga'),
    ('create_comment', 'Buat Komentar', 'Komentar di postingan'),
    ('moderate_posts', 'Moderasi Post', 'Hapus postingan/komentar orang lain'),
    ('create_announcement', 'Buat Pengumuman', 'Membuat pengumuman resmi'),
    ('manage_announcement', 'Kelola Pengumuman', 'Pin, hapus pengumuman'),
    ('view_announcements', 'Lihat Pengumuman', 'Melihat pengumuman'),
    ('manage_iuran', 'Kelola Iuran', 'Catat pembayaran, kelola kategori'),
    ('manage_expenditure', 'Kelola Pengeluaran', 'Catat pengeluaran kas'),
    ('view_iuran', 'Lihat Iuran', 'Melihat status iuran sendiri'),
    ('view_reports', 'Lihat Laporan', 'Melihat laporan darurat'),
    ('update_report_status', 'Update Laporan', 'Ubah status laporan darurat'),
  ];

  @override
  void initState() {
    super.initState();
    _selected = Set<String>.from(widget.currentPermissions);
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      await Supabase.instance.client
          .from('role_definitions')
          .update({'permissions': _selected.toList()})
          .eq('id', widget.roleId);

      widget.onSaved();
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Permissions disimpan'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
          backgroundColor: AppColors.surface,
          duration: Duration(seconds: 1),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gagal: \$e'),
          behavior: SnackBarBehavior.floating,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
          backgroundColor: AppColors.surface,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleColor = switch (widget.roleName) {
      'super_admin' => AppColors.primary,
      'admin' => Colors.orange,
      'resident' => AppColors.success,
      'security' => Colors.blue,
      _ => AppColors.textSecondary,
    };

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          widget.displayName,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: 0.2),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _allPermissions.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (_, i) {
                final perm = _allPermissions[i];
                final permId = perm.$1;
                final permName = perm.$2;
                final permDesc = perm.$3;
                final isEnabled = _selected.contains(permId);

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: isEnabled ? roleColor.withValues(alpha: 0.4) : AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(permName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                            const SizedBox(height: 2),
                            Text(permDesc, style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
                          ],
                        ),
                      ),
                      Switch(
                        value: isEnabled,
                        onChanged: (v) {
                          setState(() {
                            if (v) {
                              _selected.add(permId);
                            } else {
                              _selected.remove(permId);
                            }
                          });
                        },
                        activeTrackColor: roleColor,
                        activeThumbColor: Colors.white,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppColors.background,
              border: Border(top: BorderSide(color: AppColors.surfaceVariant.withValues(alpha: 0.3))),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: roleColor,
                      disabledBackgroundColor: roleColor.withValues(alpha: 0.35),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                          )
                        : const Text('Simpan Permissions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
