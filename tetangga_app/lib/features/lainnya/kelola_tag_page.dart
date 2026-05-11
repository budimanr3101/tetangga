import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Admin page for managing Papan Warga tags.
///
/// Add, reorder, activate/deactivate tags that appear as
/// filter chips in the timeline.
class KelolaTagPage extends StatefulWidget {
  const KelolaTagPage({super.key});

  @override
  State<KelolaTagPage> createState() => _KelolaTagPageState();
}

class _KelolaTagPageState extends State<KelolaTagPage> {
  List<Map<String, dynamic>> _tags = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTags();
  }

  Future<void> _loadTags() async {
    try {
      final response = await Supabase.instance.client
          .from('papan_warga_tags')
          .select()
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

  Future<void> _toggleActive(String tagId, bool currentActive) async {
    try {
      await Supabase.instance.client
          .from('papan_warga_tags')
          .update({'is_active': !currentActive})
          .eq('id', tagId);
      await _loadTags();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
      }
    }
  }

  Future<void> _addTag() async {
    final controller = TextEditingController();

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Tambah Tag', style: TextStyle(color: AppColors.textPrimary)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: const InputDecoration(
            hintText: 'Nama tag (huruf kecil, tanpa spasi)',
            hintStyle: TextStyle(color: AppColors.textTertiary),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Tambah'),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      try {
        final client = Supabase.instance.client;
        final userId = client.auth.currentUser!.id;
        final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();

        final tagName = result.toLowerCase().replaceAll(' ', '-');
        final maxOrder = _tags.isNotEmpty
            ? (_tags.map((t) => t['sort_order'] as int? ?? 0).reduce((a, b) => a > b ? a : b) + 1)
            : 0;

        await client.from('papan_warga_tags').insert({
          'tenant_id': profile['tenant_id'],
          'name': tagName,
          'display_name': result,
          'sort_order': maxOrder,
          'is_active': true,
        });

        await _loadTags();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Tag "$tagName" ditambahkan'),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 1),
          ));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
        }
      }
    }
  }

  Future<void> _deleteTag(String tagId, String tagName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Hapus Tag?', style: TextStyle(color: AppColors.textPrimary)),
        content: Text('Tag "$tagName" akan dihapus permanen.', style: const TextStyle(color: AppColors.textSecondary)),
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
        await Supabase.instance.client.from('papan_warga_tags').delete().eq('id', tagId);
        await _loadTags();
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
      appBar: AppBar(title: const Text('Kelola Tag')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
          : _tags.isEmpty
              ? const Center(child: Text('Belum ada tag', style: TextStyle(color: AppColors.textSecondary)))
              : RefreshIndicator(
                  onRefresh: _loadTags,
                  color: AppColors.primary,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _tags.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _buildTagItem(_tags[i]),
                  ),
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addTag,
        backgroundColor: AppColors.primary,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildTagItem(Map<String, dynamic> tag) {
    final name = tag['name'] as String;
    final isActive = tag['is_active'] as bool? ?? true;
    final tagId = tag['id'] as String;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isActive ? AppColors.border : AppColors.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          // Tag name
          Expanded(
            child: Text(
              name,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: isActive ? AppColors.textPrimary : AppColors.textTertiary,
                decoration: isActive ? null : TextDecoration.lineThrough,
              ),
            ),
          ),
          // Toggle active
          Switch(
            value: isActive,
            onChanged: (_) => _toggleActive(tagId, isActive),
            activeTrackColor: AppColors.primary,
          ),
          // Delete
          GestureDetector(
            onTap: () => _deleteTag(tagId, name),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.delete_outline, size: 18, color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }
}
