import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/features/marketplace/marketplace_page.dart'
    show ThousandsSeparatorFormatter;
import 'package:tetangga_app/shell/theme/app_theme.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

String _formatPrice(dynamic price) {
  final amount = (price is int) ? price : int.tryParse(price.toString()) ?? 0;
  return 'Rp ${amount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
}

// ---------------------------------------------------------------------------
// My Items Page
// ---------------------------------------------------------------------------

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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Dagangan', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
        content: const Text(
          'Yakin ingin menghapus dagangan ini? Tindakan ini tidak bisa dibatalkan.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal', style: TextStyle(color: AppColors.textSecondary)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        labels[status] ?? status,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color, letterSpacing: 0.2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Dagangan Saya',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
            letterSpacing: 0.2,
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: _isLoading
          ? const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary),
              ),
            )
          : _items.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: _loadMyItems,
                  color: AppColors.primary,
                  backgroundColor: AppColors.surface,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final images = List<String>.from(item['images'] ?? []);
                      final status = item['status'] as String? ?? 'tersedia';

                      return Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Content
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Thumbnail
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: images.isNotEmpty
                                        ? Image.network(
                                            images.first,
                                            width: 80,
                                            height: 80,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) => _imagePlaceholder(),
                                          )
                                        : _imagePlaceholder(),
                                  ),
                                  const SizedBox(width: 14),
                                  // Info
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item['title'] ?? '',
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.textPrimary,
                                                  height: 1.3,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            _statusBadge(status),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          _formatPrice(item['price']),
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Icon(Icons.category_outlined, size: 12, color: AppColors.textTertiary),
                                            const SizedBox(width: 4),
                                            Text(
                                              item['category'] ?? '',
                                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Divider
                            Divider(height: 1, color: AppColors.border.withValues(alpha: 0.6)),
                            // Actions
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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

  Widget _imagePlaceholder() {
    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.image_outlined, color: AppColors.textTertiary, size: 28),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(Icons.storefront_outlined, size: 36, color: AppColors.textTertiary.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: 16),
            const Text(
              'Belum ada dagangan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 6),
            const Text(
              'Mulai jual barang di Marketplace',
              style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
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
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color, letterSpacing: 0.2),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Edit Item Page
// ---------------------------------------------------------------------------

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

  late List<String> _existingImages;
  final List<XFile> _newImages = [];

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
      _showSnack('Nama barang wajib diisi');
      return;
    }
    if (priceText.isEmpty) {
      _showSnack('Harga wajib diisi');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final price = int.tryParse(priceText) ?? 0;
      final description = _descController.text.trim();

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
      if (mounted) _showSnack('Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontSize: 13)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: AppColors.surface,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primary;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close, color: AppColors.textPrimary),
        ),
        centerTitle: true,
        title: const Text(
          'Edit Dagangan',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 0.5,
            color: AppColors.surfaceVariant.withValues(alpha: 0.3),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Nama Barang'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _titleController,
                    hint: 'Sofa L bekas ...',
                    primary: primary,
                    prefixIcon: const Icon(Icons.inventory_2_outlined, size: 20, color: AppColors.textTertiary),
                  ),
                  const SizedBox(height: 20),

                  _buildLabel('Harga'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _priceController,
                    hint: 'Rp 1.500.000',
                    primary: primary,
                    prefixIcon: const Icon(Icons.payments_outlined, size: 20, color: AppColors.textTertiary),
                    keyboard: TextInputType.number,
                    inputFormatters: [ThousandsSeparatorFormatter()],
                  ),
                  const SizedBox(height: 20),

                  _buildLabel('Deskripsi (opsional)'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _descController,
                    hint: 'Ceritakan kondisi barang, ukuran, warna, dll.',
                    primary: primary,
                    prefixIcon: const Icon(Icons.notes, size: 20, color: AppColors.textTertiary),
                    maxLines: 4,
                  ),
                  const SizedBox(height: 20),

                  _buildLabel('Nomor WhatsApp'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _waController,
                    hint: '08123456789',
                    primary: primary,
                    prefixIcon: const Icon(Icons.chat_outlined, size: 20, color: AppColors.textTertiary),
                    keyboard: TextInputType.phone,
                  ),
                  const SizedBox(height: 24),

                  // Condition
                  _buildLabel('Kondisi'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _conditions.map((c) {
                      return _OptionChip(
                        label: c.$2,
                        isSelected: _condition == c.$1,
                        onTap: () => setState(() => _condition = c.$1),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),

                  // Category
                  _buildLabel('Kategori'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categories.map((c) {
                      return _OptionChip(
                        label: c,
                        isSelected: _category == c,
                        onTap: () => setState(() => _category = c),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),

                  // Photos
                  _buildLabel('Foto'),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 88,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _totalImageCount + (_totalImageCount < 3 ? 1 : 0),
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, i) {
                        if (i < _existingImages.length) {
                          return _buildExistingThumb(i);
                        } else if (i < _existingImages.length + _newImages.length) {
                          return _buildNewThumb(i - _existingImages.length);
                        } else {
                          return _PhotoAddBox(onTap: _pickPhotos);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          // Submit button
          Container(
            decoration: BoxDecoration(
              color: AppColors.background,
              border: Border(
                top: BorderSide(color: AppColors.surfaceVariant.withValues(alpha: 0.3)),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: primary,
                      disabledBackgroundColor: primary.withValues(alpha: 0.35),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                          )
                        : const Text(
                            'Simpan Perubahan',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: 0.3),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── helpers ───

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
        letterSpacing: 0.2,
      ),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    required Color primary,
    Widget? prefixIcon,
    TextInputType? keyboard,
    List<TextInputFormatter>? inputFormatters,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboard,
      inputFormatters: inputFormatters,
      maxLines: maxLines,
      style: const TextStyle(
        fontSize: 15,
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          color: AppColors.textTertiary,
          fontSize: 14,
        ),
        prefixIcon: prefixIcon,
        filled: true,
        fillColor: AppColors.background.withValues(alpha: 0.6),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: primary.withValues(alpha: 0.8),
            width: 1.5,
          ),
        ),
      ),
    );
  }

  Future<void> _pickPhotos() async {
    if (_totalImageCount >= 3) return;
    final remaining = 3 - _totalImageCount;
    final imgs = await showMultiImageSourcePicker(context, maxImages: remaining);
    if (imgs.isNotEmpty) {
      setState(() => _newImages.addAll(imgs.take(remaining)));
    }
  }

  Widget _buildExistingThumb(int index) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.network(
            _existingImages[index],
            width: 88,
            height: 88,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              width: 88,
              height: 88,
              color: AppColors.surfaceVariant,
              child: const Icon(Icons.image_outlined, color: AppColors.textTertiary),
            ),
          ),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: GestureDetector(
            onTap: () => setState(() => _existingImages.removeAt(index)),
            child: Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(color: Colors.black87, shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 12, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNewThumb(int index) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: FutureBuilder<Uint8List>(
            future: _newImages[index].readAsBytes(),
            builder: (_, snap) => snap.hasData
                ? Image.memory(snap.data!, width: 88, height: 88, fit: BoxFit.cover)
                : Container(
                    width: 88,
                    height: 88,
                    color: AppColors.surfaceVariant,
                    child: const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    ),
                  ),
          ),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: GestureDetector(
            onTap: () => setState(() => _newImages.removeAt(index)),
            child: Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(color: Colors.black87, shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 12, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Shared chip style ───

class _OptionChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _OptionChip({required this.label, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.12)
              : AppColors.surface.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.4)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _PhotoAddBox extends StatelessWidget {
  final VoidCallback onTap;

  const _PhotoAddBox({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.surfaceVariant.withValues(alpha: 0.6),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              size: 26,
              color: AppColors.textTertiary.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 4),
            Text(
              'Tambah',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppColors.textTertiary.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
