import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Page for managing per-module notification preferences.
///
/// Users can toggle push notifications on/off for each active module.
/// Emergency notifications always bypass preferences.
class NotificationPreferencesPage extends StatefulWidget {
  const NotificationPreferencesPage({super.key});

  @override
  State<NotificationPreferencesPage> createState() =>
      _NotificationPreferencesPageState();
}

class _NotificationPreferencesPageState
    extends State<NotificationPreferencesPage> {
  final _client = Supabase.instance.client;
  bool _loading = true;

  // Module definitions with display info
  static const _modules = [
    _ModuleInfo('papan_warga', 'Papan Warga', 'Komentar baru di postingan', Icons.forum_outlined),
    _ModuleInfo('pengumuman', 'Pengumuman', 'Pengumuman baru dari admin', Icons.campaign_outlined),
    _ModuleInfo('iuran', 'Iuran', 'Pengingat pembayaran iuran', Icons.payments_outlined),
    _ModuleInfo('laporan_darurat', 'Laporan Darurat', 'Laporan darurat baru', Icons.warning_amber_outlined),
    _ModuleInfo('marketplace', 'Marketplace', 'Update barang yang diminati', Icons.storefront_outlined),
  ];

  // Current preferences: module_id -> enabled
  final Map<String, bool> _preferences = {};

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    final response = await _client
        .from('notification_preferences')
        .select('module_id, enabled')
        .eq('user_id', userId);

    final prefs = <String, bool>{};
    for (final row in response as List) {
      prefs[row['module_id'] as String] = row['enabled'] as bool;
    }

    // Default all to true if no preference set
    for (final mod in _modules) {
      prefs.putIfAbsent(mod.id, () => true);
    }

    if (mounted) {
      setState(() {
        _preferences.addAll(prefs);
        _loading = false;
      });
    }
  }

  Future<void> _togglePreference(String moduleId, bool enabled) async {
    setState(() => _preferences[moduleId] = enabled);

    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    // Get tenant_id from profile
    final profile = await _client
        .from('profiles')
        .select('tenant_id')
        .eq('id', userId)
        .single();

    final tenantId = profile['tenant_id'] as String;

    await _client.from('notification_preferences').upsert(
      {
        'user_id': userId,
        'tenant_id': tenantId,
        'module_id': moduleId,
        'enabled': enabled,
      },
      onConflict: 'user_id,module_id',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Notifikasi'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Info card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.info.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline, size: 18, color: AppColors.info),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Notifikasi darurat akan selalu dikirim terlepas dari pengaturan ini.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Module toggles
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: _modules.asMap().entries.map((entry) {
                      final index = entry.key;
                      final mod = entry.value;
                      final enabled = _preferences[mod.id] ?? true;
                      final isLast = index == _modules.length - 1;

                      return Container(
                        decoration: BoxDecoration(
                          border: isLast
                              ? null
                              : const Border(
                                  bottom: BorderSide(color: AppColors.divider),
                                ),
                        ),
                        child: ListTile(
                          leading: Icon(
                            mod.icon,
                            size: 22,
                            color: enabled
                                ? AppColors.primary
                                : AppColors.textTertiary,
                          ),
                          title: Text(
                            mod.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            mod.description,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: Switch.adaptive(
                            value: enabled,
                            onChanged: (val) =>
                                _togglePreference(mod.id, val),
                            activeColor: AppColors.primary,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
    );
  }
}

class _ModuleInfo {
  final String id;
  final String name;
  final String description;
  final IconData icon;

  const _ModuleInfo(this.id, this.name, this.description, this.icon);
}
