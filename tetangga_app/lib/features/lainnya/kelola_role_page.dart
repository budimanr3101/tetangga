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

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Tambah Role', style: TextStyle(color: AppColors.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: displayNameController,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: const InputDecoration(labelText: 'Nama Tampilan', hintText: 'Ketua RT'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameController,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: const InputDecoration(labelText: 'ID Role', hintText: 'ketua_rt (huruf kecil, tanpa spasi)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Tambah')),
        ],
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
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
        }
      }
    }
  }

  Future<void> _deleteRole(String roleId, String roleName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Hapus Role?', style: TextStyle(color: AppColors.textPrimary)),
        content: Text('Role "$roleName" akan dihapus.', style: const TextStyle(color: AppColors.textSecondary)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), style: FilledButton.styleFrom(backgroundColor: AppColors.error), child: const Text('Hapus')),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await Supabase.instance.client.from('role_definitions').delete().eq('id', roleId);
        await _loadRoles();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Role')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
          : RefreshIndicator(
              onRefresh: _loadRoles,
              color: AppColors.primary,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _roles.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) => _buildRoleCard(_roles[i]),
              ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addRole,
        backgroundColor: AppColors.primary,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildRoleCard(Map<String, dynamic> role) {
    final roleName = role['role_name'] as String;
    final displayName = role['display_name'] as String;
    final permissions = List<String>.from(role['permissions'] ?? []);
    final isSystem = role['is_system'] as bool? ?? false;
    final roleId = role['id'] as String;

    return GestureDetector(
      onTap: () => _editPermissions(roleId, roleName, displayName, permissions),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(14),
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
                Icon(Icons.shield_outlined, size: 20, color: isSystem ? AppColors.primary : AppColors.textSecondary),
                const SizedBox(width: 10),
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
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                    child: const Text('Sistem', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.primary)),
                  ),
                if (!isSystem)
                  GestureDetector(
                    onTap: () => _deleteRole(roleId, roleName),
                    child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.delete_outline, size: 18, color: AppColors.error)),
                  ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
              ],
            ),
            if (permissions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: permissions.map((p) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(6)),
                  child: Text(p, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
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


/// Page to edit permissions for a role.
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

  // All available permissions in the system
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
          duration: Duration(seconds: 1),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.displayName} — Permissions'),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _allPermissions.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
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
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isEnabled ? AppColors.primary.withValues(alpha: 0.4) : AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(permName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary)),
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
                        activeTrackColor: AppColors.primary,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Simpan Permissions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
