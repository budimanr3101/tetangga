import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/features/marketplace/marketplace_page.dart'
    show ThousandsSeparatorFormatter;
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
                                  _actionButton('Edit', Icons.edit_outlined, () => _editItem(item)),
                                  const SizedBox(width: 8),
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

  Future<void> _editItem(Map<String, dynamic> item) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => _EditItemPage(item: item)),
    );
    if (result == true) _loadMyItems();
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

/// Page for editing an existing marketplace item.
class _EditItemPage extends StatefulWidget {
  final Map<String, dynamic> item;

  const _EditItemPage({required this.item});

  @override
  State<_EditItemPage> createState() => _EditItemPageState();
}

class _EditItemPageState extends State<_EditItemPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _priceController;
  late final TextEditingController _descController;
  late final TextEditingController _waController;
  late String _condition;
  late String _category;
  bool _isSubmitting = false;

  // Photo management
  late List<String> _existingImages; // URLs from database
  final List<XFile> _newImages = []; // Newly picked images

  int get _totalImageCount => _existingImages.length + _newImages.length;

  final _conditions = [
    ('baru', 'Baru'),
    ('seperti_baru', 'Seperti Baru'),
    ('bekas_bagus', 'Bekas Bagus'),
    ('bekas', 'Bekas'),
  ];

  final _categories = [
    'elektronik', 'furniture', 'pakaian', 'mainan', 'dapur', 'otomotif', 'lainnya',
  ];

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.item['title'] as String? ?? '');
    final initialPrice = (widget.item['price'] as int?) ?? 0;
    _priceController = TextEditingController(
      text: initialPrice == 0 ? '' : _formatThousands(initialPrice),
    );
    _descController = TextEditingController(text: widget.item['description'] as String? ?? '');
    _waController = TextEditingController(text: widget.item['whatsapp_number'] as String? ?? '');
    _condition = widget.item['condition'] as String? ?? 'bekas_bagus';
    _category = widget.item['category'] as String? ?? 'lainnya';
    _existingImages = List<String>.from(widget.item['images'] ?? []);
  }

  String _formatThousands(int value) {
    return value.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );
  }

  /// Returns a magnitude label like "Rp 1,5 juta" so the user can quickly
  /// confirm whether they typed thousands, ten-thousands, etc.
  String? _priceHelperText(String text) {
    final digits = text.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) return null;
    final value = int.tryParse(digits);
    if (value == null || value == 0) return null;
    if (value >= 1000000000) {
      return 'Rp ${_trimZeros(value / 1000000000)} miliar';
    }
    if (value >= 1000000) {
      return 'Rp ${_trimZeros(value / 1000000)} juta';
    }
    if (value >= 1000) {
      return 'Rp ${_trimZeros(value / 1000)} ribu';
    }
    return 'Rp $value';
  }

  String _trimZeros(double value) {
    final fixed = value.toStringAsFixed(2);
    final trimmed = fixed
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
    return trimmed.replaceAll('.', ',');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _priceController.dispose();
    _descController.dispose();
    _waController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    final priceText = _priceController.text.replaceAll(RegExp(r'[^\d]'), '');

    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama barang wajib diisi'), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    if (priceText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harga wajib diisi'), behavior: SnackBarBehavior.floating),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final price = int.tryParse(priceText) ?? 0;
      final description = _descController.text.trim();

      // Upload new images
      List<String> allImageUrls = List.from(_existingImages);
      for (final img in _newImages) {
        final bytes = await img.readAsBytes();
        final ext = img.name.split('.').last;
        final path = 'marketplace/$userId/${DateTime.now().millisecondsSinceEpoch}_${allImageUrls.length}.$ext';
        await client.storage.from('post-images').uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
        allImageUrls.add(client.storage.from('post-images').getPublicUrl(path));
      }

      await client.from('marketplace_items').update({
        'title': title,
        'price': price,
        'description': description.isNotEmpty ? description : null,
        'condition': _condition,
        'category': _category,
        'images': allImageUrls,
        'whatsapp_number': _waController.text.trim().isNotEmpty ? _waController.text.trim() : null,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', widget.item['id']);

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan: $e'), behavior: SnackBarBehavior.floating),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Dagangan')),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Nama Barang
                  TextField(
                    controller: _titleController,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Nama Barang',
                      hintText: 'Sofa L bekas',
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Harga
                  TextField(
                    controller: _priceController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      ThousandsSeparatorFormatter(),
                    ],
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'Harga (Rp)',
                      hintText: '1.500.000',
                      prefixText: 'Rp ',
                      helperText: _priceHelperText(_priceController.text),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  // Deskripsi
                  TextField(
                    controller: _descController,
                    maxLines: 3,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Deskripsi (opsional)',
                      hintText: 'Kondisi 90%, baru pakai 6 bulan',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Nomor WhatsApp
                  TextField(
                    controller: _waController,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Nomor WhatsApp',
                      hintText: '08123456789',
                      prefixIcon: Icon(Icons.chat, size: 20),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Photos section
                  const Text('Foto', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  // Existing + new images preview
                  if (_totalImageCount > 0) ...[
                    SizedBox(
                      height: 88,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _totalImageCount,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          if (i < _existingImages.length) {
                            // Existing image from URL
                            return _buildExistingImageTile(i);
                          } else {
                            // New image from XFile
                            return _buildNewImageTile(i - _existingImages.length);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  // Add photo button
                  if (_totalImageCount < 3)
                    GestureDetector(
                      onTap: () async {
                        final remaining = 3 - _totalImageCount;
                        if (remaining <= 0) return;
                        final imgs = await showMultiImageSourcePicker(context, maxImages: remaining);
                        if (imgs.isNotEmpty) {
                          setState(() => _newImages.addAll(imgs.take(remaining)));
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.camera_alt_outlined, size: 20, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Text(
                            _totalImageCount == 0 ? 'Tambah Foto' : 'Tambah Foto ($_totalImageCount/3)',
                            style: const TextStyle(fontSize: 14, color: AppColors.primary, fontWeight: FontWeight.w500),
                          ),
                        ]),
                      ),
                    ),
                  const SizedBox(height: 20),
                  // Kondisi
                  const Text('Kondisi', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _conditions.map((c) {
                      final isSelected = _condition == c.$1;
                      return GestureDetector(
                        onTap: () => setState(() => _condition = c.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          constraints: const BoxConstraints(minHeight: 44),
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: isSelected ? AppColors.primary : AppColors.border),
                          ),
                          child: Text(
                            c.$2,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                              color: isSelected ? AppColors.primary : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  // Kategori
                  const Text('Kategori', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categories.map((c) {
                      final isSelected = _category == c;
                      return GestureDetector(
                        onTap: () => setState(() => _category = c),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          constraints: const BoxConstraints(minHeight: 44),
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: isSelected ? AppColors.primary : AppColors.border),
                          ),
                          child: Text(
                            c,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                              color: isSelected ? AppColors.primary : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          // Save button
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Simpan Perubahan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExistingImageTile(int index) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            _existingImages[index],
            width: 88,
            height: 88,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              width: 88, height: 88,
              color: AppColors.surfaceVariant,
              child: const Icon(Icons.image_outlined, color: AppColors.textTertiary),
            ),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: () => setState(() => _existingImages.removeAt(index)),
            child: Container(
              width: 22, height: 22,
              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 13, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNewImageTile(int index) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: FutureBuilder<Uint8List>(
            future: _newImages[index].readAsBytes(),
            builder: (_, snap) => snap.hasData
                ? Image.memory(snap.data!, width: 88, height: 88, fit: BoxFit.cover)
                : Container(width: 88, height: 88, color: AppColors.surfaceVariant),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: () => setState(() => _newImages.removeAt(index)),
            child: Container(
              width: 22, height: 22,
              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 13, color: Colors.white),
            ),
          ),
        ),
        // "NEW" badge
        Positioned(
          bottom: 4,
          left: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(4)),
            child: const Text('BARU', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ),
      ],
    );
  }
}
