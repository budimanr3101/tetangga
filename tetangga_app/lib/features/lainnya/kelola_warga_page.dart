import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Admin page for managing residents (warga).
///
/// Shows list of all residents in the tenant with their status,
/// allows approving pending users, changing roles, and suspending.
class KelolaWargaPage extends StatefulWidget {
  const KelolaWargaPage({super.key});

  @override
  State<KelolaWargaPage> createState() => _KelolaWargaPageState();
}

class _KelolaWargaPageState extends State<KelolaWargaPage> {
  List<Map<String, dynamic>> _residents = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadResidents();
  }

  Future<void> _loadResidents() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;

      // Get current user's tenant
      final profile = await client
          .from('profiles')
          .select('tenant_id')
          .eq('id', userId)
          .single();

      final tenantId = profile['tenant_id'] as String;

      // Load all profiles in this tenant with their roles
      final profiles = await client
          .from('profiles')
          .select('*, user_roles(role_name)')
          .eq('tenant_id', tenantId)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _residents = List<Map<String, dynamic>>.from(profiles);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gagal memuat: $e'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  Future<void> _updateStatus(String userId, String newStatus) async {
    try {
      await Supabase.instance.client
          .from('profiles')
          .update({'status': newStatus})
          .eq('id', userId);
      await _loadResidents();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Status diperbarui ke $newStatus'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 1),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gagal: $e'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  Future<void> _changeRole(String userId, String tenantId, String currentRole, String newRole) async {
    try {
      final client = Supabase.instance.client;
      // Remove old role
      await client
          .from('user_roles')
          .delete()
          .eq('user_id', userId)
          .eq('tenant_id', tenantId)
          .eq('role_name', currentRole);
      // Add new role
      await client.from('user_roles').insert({
        'user_id': userId,
        'tenant_id': tenantId,
        'role_name': newRole,
      });
      await _loadResidents();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Role diubah ke $newRole'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 1),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gagal: $e'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(
        title: const Text('Kelola Warga'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
          : _residents.isEmpty
              ? const Center(
                  child: Text('Belum ada warga', style: TextStyle(color: AppColors.textSecondary)),
                )
              : RefreshIndicator(
                  onRefresh: _loadResidents,
                  color: AppColors.primary,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _residents.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) => _buildResidentCard(_residents[index]),
                  ),
                ),
    );
  }

  Widget _buildResidentCard(Map<String, dynamic> resident) {
    final name = resident['display_name'] as String? ?? 'Anonim';
    final unit = resident['unit_label'] as String? ?? '';
    final status = resident['status'] as String? ?? 'pending';
    final phone = resident['phone'] as String? ?? '';
    final tenantId = resident['tenant_id'] as String;
    final userId = resident['id'] as String;

    // Get roles
    final roles = (resident['user_roles'] as List<dynamic>?)
            ?.map((r) => (r as Map<String, dynamic>)['role_name'] as String)
            .toList() ??
        [];
    final primaryRole = roles.isNotEmpty ? roles.first : 'resident';

    // Status color
    final Color statusColor;
    final String statusLabel;
    switch (status) {
      case 'active':
        statusColor = AppColors.success;
        statusLabel = 'Aktif';
        break;
      case 'suspended':
        statusColor = AppColors.error;
        statusLabel = 'Ditangguhkan';
        break;
      default:
        statusColor = AppColors.secondary;
        statusLabel = 'Menunggu';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceVariant,
            ),
            child: Center(
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: statusColor),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '$unit · $primaryRole${phone.isNotEmpty ? ' · $phone' : ''}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Action menu
          GestureDetector(
            onTap: () => _showActions(context, userId, tenantId, name, status, primaryRole),
            behavior: HitTestBehavior.opaque,
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.more_vert, size: 18, color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  void _showActions(BuildContext context, String userId, String tenantId, String name, String status, String currentRole) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(width: 36, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
              ),
              const SizedBox(height: 12),
              // Approve (if pending)
              if (status == 'pending')
                _actionTile(ctx, Icons.check_circle_outline, 'Setujui', AppColors.success, () {
                  Navigator.of(ctx).pop();
                  _updateStatus(userId, 'active');
                }),
              // Activate (if suspended)
              if (status == 'suspended')
                _actionTile(ctx, Icons.check_circle_outline, 'Aktifkan Kembali', AppColors.success, () {
                  Navigator.of(ctx).pop();
                  _updateStatus(userId, 'active');
                }),
              // Change role
              _actionTile(ctx, Icons.shield_outlined, 'Ubah Role → ${currentRole == 'resident' ? 'Admin' : 'Resident'}', AppColors.primary, () {
                Navigator.of(ctx).pop();
                final newRole = currentRole == 'resident' ? 'admin' : 'resident';
                _changeRole(userId, tenantId, currentRole, newRole);
              }),
              // Suspend (if active)
              if (status == 'active')
                _actionTile(ctx, Icons.block, 'Tangguhkan', AppColors.error, () {
                  Navigator.of(ctx).pop();
                  _updateStatus(userId, 'suspended');
                }),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Widget _actionTile(BuildContext ctx, IconData icon, String label, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 14),
            Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: color)),
          ],
        ),
      ),
    );
  }
}
