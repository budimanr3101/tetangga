import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Admin page for managing residents (warga).
///
/// Shows list of all residents in the tenant with their status,
/// allows approving pending users, changing roles, and suspending.
class KelolaWargaPage extends StatefulWidget {
   KelolaWargaPage({super.key});

  @override
  State<KelolaWargaPage> createState() => _KelolaWargaPageState();
}

class _KelolaWargaPageState extends State<KelolaWargaPage> {
  List<Map<String, dynamic>> _residents = [];
  bool _isLoading = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadResidents();
  }

  Future<void> _loadResidents() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;

      final profile = await client
          .from('profiles')
          .select('tenant_id')
          .eq('id', userId)
          .single();

      final tenantId = profile['tenant_id'] as String;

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
      if (mounted) setState(() => _isLoading = false);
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
          shape:  RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          duration:  Duration(seconds: 1),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gagal: $e'),
          behavior: SnackBarBehavior.floating,
          shape:  RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        ));
      }
    }
  }

  Future<void> _changeRole(String userId, String tenantId, String currentRole, String newRole) async {
    try {
      final client = Supabase.instance.client;
      await client
          .from('user_roles')
          .delete()
          .eq('user_id', userId)
          .eq('tenant_id', tenantId)
          .eq('role_name', currentRole);
      await client.from('user_roles').insert({
        'user_id': userId,
        'tenant_id': tenantId,
        'role_name': newRole,
      });
      await _loadResidents();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Role diubah ke \$newRole'),
          behavior: SnackBarBehavior.floating,
          shape:  RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          duration:  Duration(seconds: 1),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gagal: \$e'),
          behavior: SnackBarBehavior.floating,
          shape:  RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        ));
      }
    }
  }

  List<Map<String, dynamic>> get _filteredResidents {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _residents;
    return _residents.where((r) {
      final name = (r['display_name'] as String? ?? '').toLowerCase();
      final unit = (r['unit_label'] as String? ?? '').toLowerCase();
      final phone = (r['phone'] as String? ?? '').toLowerCase();
      return name.contains(q) || unit.contains(q) || phone.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final total = _residents.length;
    final active = _residents.where((r) => r['status'] == 'active').length;
    final pending = _residents.where((r) => r['status'] == 'pending').length;
    final suspended = _residents.where((r) => r['status'] == 'suspended').length;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title:  Text(
          'Kelola Warga',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface, letterSpacing: 0.2),
        ),
        iconTheme:  IconThemeData(color: Theme.of(context).colorScheme.onSurface),
      ),
      body: _isLoading
          ?  Center(child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary))
          : RefreshIndicator(
              onRefresh: _loadResidents,
              color: AppColors.primary,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: CustomScrollView(
                physics:  AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Stats header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding:  EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Row(
                        children: [
                          _statCard(total.toString(), 'Total', AppColors.primary),
                           SizedBox(width: 8),
                          _statCard(active.toString(), 'Aktif', AppColors.success),
                           SizedBox(width: 8),
                          _statCard(pending.toString(), 'Pending', AppColors.secondary),
                           SizedBox(width: 8),
                          _statCard(suspended.toString(), 'Suspend', AppColors.error),
                        ],
                      ),
                    ),
                  ),
                  // Search
                  SliverToBoxAdapter(
                    child: Padding(
                      padding:  EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Theme.of(context).dividerColor),
                        ),
                        child: TextField(
                          onChanged: (v) => setState(() => _search = v),
                          style:  TextStyle(fontSize: 15, color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w500),
                          decoration: InputDecoration(
                            hintText: 'Cari nama atau unit...',
                            hintStyle:  TextStyle(color: Theme.of(context).hintColor, fontSize: 14),
                            prefixIcon:  Icon(Icons.search, size: 20, color: Theme.of(context).hintColor),
                            filled: true,
                            fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                            contentPadding:  EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // List
                  if (_filteredResidents.isEmpty)
                     SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.group_off_outlined, size: 48, color: Theme.of(context).hintColor),
                              SizedBox(height: 12),
                              Text('Tidak ada warga', style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (ctx, i) => Padding(
                          padding:  EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                          child: _buildResidentCard(_filteredResidents[i]),
                        ),
                        childCount: _filteredResidents.length,
                      ),
                    ),
                   SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
    );
  }

  Widget _statCard(String value, String label, Color color) {
    return Expanded(
      child: Container(
        padding:  EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
             SizedBox(height: 2),
            Text(label, style:  TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).hintColor)),
          ],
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

    final roles = (resident['user_roles'] as List<dynamic>?)
            ?.map((r) => (r as Map<String, dynamic>)['role_name'] as String)
            .toList() ??
        [];
    final primaryRole = roles.isNotEmpty ? roles.first : 'resident';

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

    final roleColor = _roleColor(primaryRole);

    return Container(
      padding:  EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: roleColor.withValues(alpha: 0.12),
              border: Border.all(color: roleColor.withValues(alpha: 0.3), width: 1.5),
            ),
            child: Center(
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: roleColor),
              ),
            ),
          ),
           SizedBox(width: 12),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style:  TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                  overflow: TextOverflow.ellipsis,
                ),
                 SizedBox(height: 2),
                Text(
                  '${unit.isNotEmpty ? '$unit · ' : ''}${phone.isNotEmpty ? phone : '-'}',
                  style:  TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis,
                ),
                 SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      padding:  EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: statusColor),
                      ),
                    ),
                     SizedBox(width: 6),
                    Container(
                      padding:  EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: roleColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        primaryRole.toUpperCase(),
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: roleColor),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
           SizedBox(width: 6),
          // Action menu
          GestureDetector(
            onTap: () => _showActions(context, userId, tenantId, name, status, primaryRole),
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding:  EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child:  Icon(Icons.more_vert, size: 18, color: Theme.of(context).hintColor),
            ),
          ),
        ],
      ),
    );
  }

  Color _roleColor(String role) {
    return switch (role) {
      'super_admin' => AppColors.primary,
      'admin' => Colors.orange,
      'security' => Colors.blue,
      _ => Theme.of(context).colorScheme.onSurfaceVariant,
    };
  }

  void _showActions(BuildContext ctx, String userId, String tenantId, String name, String status, String currentRole) {
    showModalBottomSheet(
      context: ctx,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: Container(
          decoration:  BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
              Text(name, style:  TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface)),
               SizedBox(height: 12),
              if (status == 'pending')
                _actionTile(Icons.check_circle_outline, 'Setujui', AppColors.success, () {
                  Navigator.of(ctx).pop();
                  _updateStatus(userId, 'active');
                }),
              if (status == 'suspended')
                _actionTile(Icons.check_circle_outline, 'Aktifkan Kembali', AppColors.success, () {
                  Navigator.of(ctx).pop();
                  _updateStatus(userId, 'active');
                }),
              _actionTile(Icons.shield_outlined, "Ubah Role → ${currentRole == 'resident' ? 'Admin' : 'Resident'}", AppColors.primary, () {
                Navigator.of(ctx).pop();
                final newRole = currentRole == 'resident' ? 'admin' : 'resident';
                _changeRole(userId, tenantId, currentRole, newRole);
              }),
              if (status == 'active')
                _actionTile(Icons.block, 'Tangguhkan', AppColors.error, () {
                  Navigator.of(ctx).pop();
                  _updateStatus(userId, 'suspended');
                }),
               SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionTile(IconData icon, String label, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin:  EdgeInsets.only(bottom: 6),
        padding:  EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.15)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
             SizedBox(width: 12),
            Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color)),
             Spacer(),
            Icon(Icons.chevron_right, size: 18, color: color.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }
}
