import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Page for managing the current user's marketplace items.
///
/// Shows all items posted by the user with options to:
/// - Mark as sold (terjual)
/// - Mark as reserved (dipesan)
/// - Reactivate (tersedia)
/// - Delete item
class MyItemsPage extends StatefulWidget {
  const MyItemsPage({super.key});

  @override
  State<MyItemsPage> createState() => _MyItemsPageState();
}

class _MyItemsPageState extends State<MyItemsPage> {
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMyItems();
  }

  Future<void> _loadMyItems() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      final response = await client
          .from('marketplace_items')
          .select()
          .eq('seller_id', userId)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _items = List<Map<String, dynamic>>.from(response);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateStatus(String itemId, String newStatus) async {
    await Supabase.instance.client
        .from('marketplace_items')
        .update({'status': newStatus, 'updated_at': DateTime.now().toIso8601String()})
        .eq('id', itemId);
    _loadMyItems();
  }

  Future<void> _deleteItem(String itemId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Hapus Dagangan', style: TextStyle(color: AppColors.textPrimary)),
        content: const Text(
          'Yakin ingin menghapus dagangan ini? Tindakan ini tidak bisa dibatalkan.',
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
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await Supabase.instance.client
          .from('marketplace_items')
          .delete()
          .eq('id', itemId);
      _loadMyItems();
    }
  }

  String _formatPrice(dynamic price) {
    final amount = (price is int) ? price : int.tryParse(price.toString()) ?? 0;
    return 'Rp ${amount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
  }

  Widget _statusBadge(String status) {
    final colors = {
      'tersedia': AppColors.success,
      'dipesan': AppColors.warning,
      'terjual': AppColors.textTertiary,
    };
    final labels = {
      'tersedia': 'Tersedia',
      'dipesan': 'Dipesan',
      'terjual': 'Terjual',
    };
    final color = colors[status] ?? AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        labels[status] ?? status,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dagangan Saya')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
          : _items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.storefront_outlined, size: 48, color: AppColors.textTertiary.withValues(alpha: 0.5)),
                      const SizedBox(height: 12),
                      const Text('Belum ada dagangan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                      const SizedBox(height: 4),
                      const Text('Mulai jual barang di Marketplace', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadMyItems,
                  color: AppColors.primary,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final images = List<String>.from(item['images'] ?? []);
                      final status = item['status'] as String? ?? 'tersedia';

                      return Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Image + info
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Thumbnail
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: images.isNotEmpty
                                        ? Image.network(
                                            images.first,
                                            width: 72,
                                            height: 72,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) => Container(
                                              width: 72, height: 72,
                                              color: AppColors.surfaceVariant,
                                              child: const Icon(Icons.image_outlined, color: AppColors.textTertiary),
                                            ),
                                          )
                                        : Container(
                                            width: 72, height: 72,
                                            color: AppColors.surfaceVariant,
                                            child: const Icon(Icons.image_outlined, color: AppColors.textTertiary),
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
                                                item['title'] ?? '',
                                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            _statusBadge(status),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _formatPrice(item['price']),
                                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item['category'] ?? '',
                                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Actions
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: const BoxDecoration(
                                border: Border(top: BorderSide(color: AppColors.divider)),
                              ),
                              child: Row(
                                children: [
                                  if (status == 'tersedia') ...[
                                    _actionButton('Dipesan', Icons.bookmark_outline, () => _updateStatus(item['id'], 'dipesan')),
                                    const SizedBox(width: 8),
                                    _actionButton('Terjual', Icons.check_circle_outline, () => _updateStatus(item['id'], 'terjual')),
                                  ] else if (status == 'dipesan') ...[
                                    _actionButton('Tersedia', Icons.refresh, () => _updateStatus(item['id'], 'tersedia')),
                                    const SizedBox(width: 8),
                                    _actionButton('Terjual', Icons.check_circle_outline, () => _updateStatus(item['id'], 'terjual')),
                                  ] else ...[
                                    _actionButton('Aktifkan Lagi', Icons.refresh, () => _updateStatus(item['id'], 'tersedia')),
                                  ],
                                  const Spacer(),
                                  _actionButton('Hapus', Icons.delete_outline, () => _deleteItem(item['id']), isDestructive: true),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  Widget _actionButton(String label, IconData icon, VoidCallback onTap, {bool isDestructive = false}) {
    final color = isDestructive ? AppColors.error : AppColors.primary;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: color)),
          ],
        ),
      ),
    );
  }
}
