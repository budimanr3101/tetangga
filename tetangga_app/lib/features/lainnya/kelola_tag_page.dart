import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Admin page for managing tags (papan_warga_tags).
///
/// Supports toggling active state, adding/editing tags,
/// and reordering via /sort-tags edge function.
class KelolaTagPage extends StatefulWidget {
   KelolaTagPage({super.key});

  @override
  State<KelolaTagPage> createState() => _KelolaTagPageState();
}

class _KelolaTagPageState extends State<KelolaTagPage> {
  List<Map<String, dynamic>> _tags = [];
  bool _isLoading = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadTags();
  }

  Future<void> _loadTags() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();

      final response = await client
          .from('papan_warga_tags')
          .select()
          .eq('tenant_id', profile['tenant_id'])
          .order('sort_order', ascending: true);

      if (mounted) {
        setState(() {
          _tags = List<Map<String, dynamic>>.from(response);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleActive(String tagId, bool newValue) async {
    try {
      await Supabase.instance.client
          .from('papan_warga_tags')
          .update({'is_active': newValue})
          .eq('id', tagId);
      await _loadTags();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(newValue ? 'Tag diaktifkan' : 'Tag dinonaktifkan'),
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

  Future<void> _saveTag(String? id, String name, int sortOrder, String colorHex) async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();

      if (id != null) {
        await client
            .from('papan_warga_tags')
            .update({'name': name, 'sort_order': sortOrder, 'color': colorHex})
            .eq('id', id);
      } else {
        await client.from('papan_warga_tags').insert({
          'tenant_id': profile['tenant_id'],
          'name': name,
          'sort_order': sortOrder,
          'color': colorHex,
          'is_active': true,
        });
      }

      await _loadTags();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(id != null ? 'Tag diperbarui' : 'Tag ditambahkan'),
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

  Future<void> _deleteTag(String tagId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title:  Text('Hapus Tag?', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w700)),
        content:  Text('Tag akan dihapus.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child:  Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child:  Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await Supabase.instance.client.from('papan_warga_tags').delete().eq('id', tagId);
        await _loadTags();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar( SnackBar(
            content: Text('Tag dihapus'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            duration: Duration(seconds: 1),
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
  }

  Future<void> _confirmToggle(String tagId, String tagName, bool newValue) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(newValue ? 'Aktifkan Tag?' : 'Nonaktifkan Tag?', style:  TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w700)),
        content: Text('Tag "$tagName" akan ${newValue ? 'diaktifkan' : 'dinonaktifkan'}.', style:  TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child:  Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: newValue ? AppColors.success : AppColors.error),
            child: Text(newValue ? 'Aktifkan' : 'Nonaktifkan'),
          ),
        ],
      ),
    );

    if (confirmed == true) await _toggleActive(tagId, newValue);
  }

  List<Map<String, dynamic>> get _filteredTags {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _tags;
    return _tags.where((t) => ((t['name'] as String?) ?? '').toLowerCase().contains(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final total = _tags.length;
    final active = _tags.where((t) => (t['is_active'] as bool? ?? false)).length;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title:  Text(
          'Kelola Tag',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface, letterSpacing: 0.2),
        ),
        iconTheme:  IconThemeData(color: Theme.of(context).colorScheme.onSurface),
      ),
      body: _isLoading
          ?  Center(child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary))
          : RefreshIndicator(
              onRefresh: _loadTags,
              color: AppColors.primary,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: CustomScrollView(
                physics:  AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Stats
                  SliverToBoxAdapter(
                    child: Padding(
                      padding:  EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Row(
                        children: [
                          _statCard(total.toString(), 'Total Tag', AppColors.primary),
                           SizedBox(width: 10),
                          _statCard(active.toString(), 'Aktif', AppColors.success),
                           SizedBox(width: 10),
                          _statCard((total - active).toString(), 'Tidak Aktif', Theme.of(context).hintColor),
                        ],
                      ),
                    ),
                  ),
                  // Add button
                  SliverToBoxAdapter(
                    child: Padding(
                      padding:  EdgeInsets.symmetric(horizontal: 16),
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: () => _showTagSheet(null),
                          icon:  Icon(Icons.add, size: 18),
                          label:  Text('Tambah Tag', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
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
                   SliverToBoxAdapter(child: SizedBox(height: 12)),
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
                            hintText: 'Cari tag...',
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
                   SliverToBoxAdapter(child: SizedBox(height: 12)),
                  // List
                  if (_filteredTags.isEmpty)
                     SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.label_off_outlined, size: 48, color: Theme.of(context).hintColor),
                              SizedBox(height: 12),
                              Text('Belum ada tag', style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant)),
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
                          child: _buildTagCard(_filteredTags[i]),
                        ),
                        childCount: _filteredTags.length,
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

  Widget _buildTagCard(Map<String, dynamic> tag) {
    final name = tag['name'] as String;
    final isActive = tag['is_active'] as bool? ?? false;
    final colorHex = tag['color'] as String?;
    final tagId = tag['id'] as String;

    Color tagColor = AppColors.primary;
    if (colorHex != null && colorHex.isNotEmpty) {
      try {
        tagColor = Color(int.parse(colorHex.replaceAll('#', '0xff')));
      } catch (_) {}
    }

    return Container(
      padding:  EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tagColor.withValues(alpha: 0.12),
              border: Border.all(color: tagColor.withValues(alpha: 0.3), width: 1.5),
            ),
            child: Center(
              child: Icon(
                Icons.label_outline,
                size: 20,
                color: tagColor,
              ),
            ),
          ),
           SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style:  TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                  overflow: TextOverflow.ellipsis,
                ),
                 SizedBox(height: 4),
                Container(
                  padding:  EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isActive ? AppColors.success.withValues(alpha: 0.12) : Theme.of(context).hintColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isActive ? 'Aktif' : 'Tidak Aktif',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isActive ? AppColors.success : Theme.of(context).hintColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
           SizedBox(width: 8),
          // Toggle switch
          Switch(
            value: isActive,
            onChanged: (v) => _confirmToggle(tagId, name, v),
            activeTrackColor: AppColors.success,
            activeThumbColor: Colors.white,
          ),
           SizedBox(width: 4),
          // More actions
          GestureDetector(
            onTap: () => _showTagActions(tagId, name),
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

  void _showTagActions(String tagId, String tagName) {
    showModalBottomSheet(
      context: context,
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
              Text(tagName, style:  TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface)),
               SizedBox(height: 12),
              _actionTile(Icons.edit_outlined, 'Edit Tag', AppColors.primary, () {
                Navigator.of(context).pop();
                _showTagSheet(tagId);
              }),
              _actionTile(Icons.delete_outline, 'Hapus Tag', AppColors.error, () {
                Navigator.of(context).pop();
                _deleteTag(tagId);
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

  void _showTagSheet(String? tagId) {
    final tag = tagId != null ? _tags.firstWhere((t) => t['id'] == tagId, orElse: () => <String, dynamic>{}) : null;
    final nameController = TextEditingController(text: tag?['name'] as String? ?? '');
    final sortController = TextEditingController(text: (tag?['sort_order'] as int?)?.toString() ?? '');

    Color selectedColor = AppColors.primary;
    final colorHex = tag?['color'] as String?;
    if (colorHex != null && colorHex.isNotEmpty) {
      try {
        selectedColor = Color(int.parse(colorHex.replaceAll('#', '0xff')));
      } catch (_) {}
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _TagSheet(
        isEdit: tagId != null,
        nameController: nameController,
        sortController: sortController,
        initialColor: selectedColor,
        onSave: (name, sort, color) {
          Navigator.of(context).pop();
          _saveTag(
            tagId,
            name,
            sort,
            '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
          );
        },
      ),
    );
  }
}

/// ─── Tag Form BottomSheet ──────────────────────────────────────────────────

class _TagSheet extends StatefulWidget {
  final bool isEdit;
  final TextEditingController nameController;
  final TextEditingController sortController;
  final Color initialColor;
  final void Function(String name, int sort, Color color) onSave;

   _TagSheet({
    required this.isEdit,
    required this.nameController,
    required this.sortController,
    required this.initialColor,
    required this.onSave,
  });

  @override
  State<_TagSheet> createState() => _TagSheetState();
}

class _TagSheetState extends State<_TagSheet> {
  late Color _color;

  static final _presetColors = [
    AppColors.primary,
    Colors.red,
    Colors.orange,
    Colors.green,
    Colors.blue,
    Colors.purple,
    Colors.teal,
    Colors.indigo,
    Colors.pink,
    Colors.cyan,
  ];

  @override
  void initState() {
    super.initState();
    _color = widget.initialColor;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration:  BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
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
                decoration: BoxDecoration(color: Theme.of(context).dividerColor, borderRadius: BorderRadius.circular(2)),
              ),
            ),
             SizedBox(height: 16),
            Text(
              widget.isEdit ? 'Edit Tag' : 'Tambah Tag',
              style:  TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
            ),
             SizedBox(height: 4),
            Text(
              widget.isEdit ? 'Perbarui nama dan warna tag.' : 'Buat tag baru untuk kategori postingan.',
              style:  TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
             SizedBox(height: 16),
            TextField(
              controller: widget.nameController,
              style:  TextStyle(color: Theme.of(context).colorScheme.onSurface),
              decoration: _sheetInputDecoration('Nama Tag', 'Informasi'),
            ),
             SizedBox(height: 12),
            TextField(
              controller: widget.sortController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style:  TextStyle(color: Theme.of(context).colorScheme.onSurface),
              decoration: _sheetInputDecoration('Urutan (Sort Order)', '1'),
            ),
             SizedBox(height: 16),
             Text('Warna Tag', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface)),
             SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _presetColors.map((c) {
                final selected = c == _color;
                return GestureDetector(
                  onTap: () => setState(() => _color = c),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(color: Colors.white, width: 3)
                          : Border.all(color: Theme.of(context).dividerColor),
                      boxShadow: selected
                          ? [BoxShadow(color: c.withValues(alpha: 0.4), blurRadius: 8)]
                          : null,
                    ),
                    child: selected ?  Center(child: Icon(Icons.check, size: 18, color: Colors.white)) : null,
                  ),
                );
              }).toList(),
            ),
             SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () {
                  final name = widget.nameController.text.trim();
                  final sort = int.tryParse(widget.sortController.text.trim()) ?? 0;
                  if (name.isNotEmpty) widget.onSave(name, sort, _color);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(widget.isEdit ? 'Simpan' : 'Tambah', style:  TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
             SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
                  side:  BorderSide(color: Theme.of(context).dividerColor),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child:  Text('Batal', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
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
      labelStyle:  TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
      hintStyle:  TextStyle(color: Theme.of(context).hintColor, fontSize: 14),
      filled: true,
      fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide:  BorderSide(color: Theme.of(context).dividerColor)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide:  BorderSide(color: Theme.of(context).dividerColor)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide:  BorderSide(color: AppColors.primary, width: 1.5)),
    );
  }
}
