import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Page for managing per-module notification preferences.
///
/// Users can toggle push notifications on/off for each active module.
/// Emergency notifications always bypass preferences.
class NotificationPreferencesPage extends StatefulWidget {
  NotificationPreferencesPage({super.key});

  @override
  State<NotificationPreferencesPage> createState() =>
      _NotificationPreferencesPageState();
}

class _NotificationPreferencesPageState
    extends State<NotificationPreferencesPage> {
  final _client = Supabase.instance.client;
  bool _loading = true;

  // Module definitions with display info
  static final _modules = [
    _ModuleInfo(
      'papan_warga',
      'Papan Warga',
      'Komentar baru di postingan',
      Icons.forum_outlined,
      AppColors.info,
    ),
    _ModuleInfo(
      'pengumuman',
      'Pengumuman',
      'Pengumuman baru dari admin',
      Icons.campaign_outlined,
      AppColors.warning,
    ),
    _ModuleInfo(
      'iuran',
      'Iuran',
      'Pengingat pembayaran iuran',
      Icons.payments_outlined,
      AppColors.success,
    ),
    _ModuleInfo(
      'laporan_darurat',
      'Laporan Darurat',
      'Laporan darurat baru',
      Icons.warning_amber_outlined,
      AppColors.error,
    ),
    _ModuleInfo(
      'marketplace',
      'Marketplace',
      'Update barang yang diminati',
      Icons.storefront_outlined,
      AppColors.secondary,
    ),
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

    await _client.from('notification_preferences').upsert({
      'user_id': userId,
      'tenant_id': tenantId,
      'module_id': moduleId,
      'enabled': enabled,
    }, onConflict: 'user_id,module_id');
  }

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
        title: Text(
          'Pengaturan Notifikasi',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        leading: IconButton(
          icon: Container(
            padding: EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Icon(Icons.arrow_back_ios_new, size: 16),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            )
          : ListView(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              children: [
                // Info card
                _stagger(
                  0,
                  Container(
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.info.withValues(alpha: 0.10),
                          AppColors.info.withValues(alpha: 0.03),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.info.withValues(alpha: 0.15),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.info.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.info_outline,
                            size: 20,
                            color: AppColors.info,
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Notifikasi darurat akan selalu dikirim terlepas dari pengaturan ini.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 24),
                // Section label
                _stagger(
                  1,
                  Row(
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
                        'Modul Notifikasi',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 8),
                // Module toggles
                _stagger(
                  2,
                  Container(
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Theme.of(context).dividerColor),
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
                                : Border(
                                    bottom: BorderSide(
                                      color: Theme.of(context).dividerColor,
                                    ),
                                  ),
                          ),
                          child: ListTile(
                            tileColor: Colors.transparent,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: enabled
                                    ? mod.iconColor.withValues(alpha: 0.12)
                                    : AppColors.surfaceVariant,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                mod.icon,
                                size: 20,
                                color: enabled
                                    ? mod.iconColor
                                    : Theme.of(context).hintColor,
                              ),
                            ),
                            title: Text(
                              mod.name,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: enabled
                                    ? Theme.of(context).colorScheme.onSurface
                                    : Theme.of(context).hintColor,
                              ),
                            ),
                            subtitle: Text(
                              mod.description,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            trailing: SizedBox(
                              width: 48,
                              height: 32,
                              child: FittedBox(
                                fit: BoxFit.contain,
                                child: Switch.adaptive(
                                  value: enabled,
                                  onChanged: (val) =>
                                      _togglePreference(mod.id, val),
                                  activeTrackColor: AppColors.primary,
                                  inactiveTrackColor: AppColors.surfaceVariant,
                                  thumbColor: WidgetStateProperty.resolveWith((
                                    states,
                                  ) {
                                    if (states.contains(WidgetState.selected)) {
                                      return Colors.white;
                                    }
                                    return Theme.of(context).hintColor;
                                  }),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                SizedBox(height: 32),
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
  final Color iconColor;

  _ModuleInfo(this.id, this.name, this.description, this.icon, this.iconColor);
}
