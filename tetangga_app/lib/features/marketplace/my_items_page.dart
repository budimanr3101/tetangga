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
   MyItemsPage({super.key});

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
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title:  Text('Hapus Dagangan', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w700)),
        content:  Text(
          'Yakin ingin menghapus dagangan ini? Tindakan ini tidak bisa dibatalkan.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child:  Text('Batal', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child:  Text('Hapus'),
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
      'terjual': Theme.of(context).hintColor,
    };
    final labels = {
      'tersedia': 'Tersedia',
      'dipesan': 'Dipesan',
      'terjual': 'Terjual',
    };
    final color = colors[status] ?? Theme.of(context).colorScheme.onSurfaceVariant;

    return Container(
      padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title:  Text(
          'Dagangan Saya',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurface,
            letterSpacing: 0.2,
          ),
        ),
        iconTheme:  IconThemeData(color: Theme.of(context).colorScheme.onSurface),
      ),
      body: _isLoading
          ?  Center(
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
                  backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: ListView.separated(
                    padding:  EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) =>  SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final images = List<String>.from(item['images'] ?? []);
                      final status = item['status'] as String? ?? 'tersedia';

                      return Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Theme.of(context).dividerColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Content
                            Padding(
                              padding:  EdgeInsets.all(14),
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
                                   SizedBox(width: 14),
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
                                                style:  TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                  color: Theme.of(context).colorScheme.onSurface,
                                                  height: 1.3,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                             SizedBox(width: 8),
                                            _statusBadge(status),
                                          ],
                                        ),
                                         SizedBox(height: 6),
                                        Text(
                                          _formatPrice(item['price']),
                                          style:  TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                         SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Icon(Icons.category_outlined, size: 12, color: Theme.of(context).hintColor),
                                             SizedBox(width: 4),
                                            Text(
                                              item['category'] ?? '',
                                              style:  TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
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
                            Divider(height: 1, color: Theme.of(context).dividerColor.withValues(alpha: 0.6)),
                            // Actions
                            Padding(
                              padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              child: Row(
                                children: [
                                  _actionButton('Edit', Icons.edit_outlined, () => _editItem(item)),
                                   SizedBox(width: 8),
                                  if (status == 'tersedia') ...[
                                    _actionButton('Dipesan', Icons.bookmark_outline, () => _updateStatus(item['id'], 'dipesan')),
                                     SizedBox(width: 8),
                                    _actionButton('Terjual', Icons.check_circle_outline, () => _updateStatus(item['id'], 'terjual')),
                                  ] else if (status == 'dipesan') ...[
                                    _actionButton('Tersedia', Icons.refresh, () => _updateStatus(item['id'], 'tersedia')),
                                     SizedBox(width: 8),
                                    _actionButton('Terjual', Icons.check_circle_outline, () => _updateStatus(item['id'], 'terjual')),
                                  ] else ...[
                                    _actionButton('Aktifkan Lagi', Icons.refresh, () => _updateStatus(item['id'], 'tersedia')),
                                  ],
                                   Spacer(),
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
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child:  Icon(Icons.image_outlined, color: Theme.of(context).hintColor, size: 28),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding:  EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                shape: BoxShape.circle,
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Icon(Icons.storefront_outlined, size: 36, color: Theme.of(context).hintColor.withValues(alpha: 0.6)),
            ),
             SizedBox(height: 16),
             Text(
              'Belum ada dagangan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
            ),
             SizedBox(height: 6),
             Text(
              'Mulai jual barang di Marketplace',
              style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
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
        padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
             SizedBox(width: 4),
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

   _EditItemPage({required this.item});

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
        await client.storage.from('post-images').uploadBinary(path, bytes, fileOptions:  FileOptions(upsert: true));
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
        content: Text(msg, style:  TextStyle(fontSize: 13)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primary;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon:  Icon(Icons.close, color: Theme.of(context).colorScheme.onSurface),
        ),
        centerTitle: true,
        title:  Text(
          'Edit Dagangan',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
        ),
        bottom: PreferredSize(
          preferredSize:  Size.fromHeight(1),
          child: Container(
            height: 0.5,
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding:  EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Nama Barang'),
                   SizedBox(height: 8),
                  _buildInput(
                    controller: _titleController,
                    hint: 'Sofa L bekas ...',
                    primary: primary,
                    prefixIcon:  Icon(Icons.inventory_2_outlined, size: 20, color: Theme.of(context).hintColor),
                  ),
                   SizedBox(height: 20),

                  _buildLabel('Harga'),
                   SizedBox(height: 8),
                  _buildInput(
                    controller: _priceController,
                    hint: 'Rp 1.500.000',
                    primary: primary,
                    prefixIcon:  Icon(Icons.payments_outlined, size: 20, color: Theme.of(context).hintColor),
                    keyboard: TextInputType.number,
                    inputFormatters: [ThousandsSeparatorFormatter()],
                  ),
                   SizedBox(height: 20),

                  _buildLabel('Deskripsi (opsional)'),
                   SizedBox(height: 8),
                  _buildInput(
                    controller: _descController,
                    hint: 'Ceritakan kondisi barang, ukuran, warna, dll.',
                    primary: primary,
                    prefixIcon:  Icon(Icons.notes, size: 20, color: Theme.of(context).hintColor),
                    maxLines: 4,
                  ),
                   SizedBox(height: 20),

                  _buildLabel('Nomor WhatsApp'),
                   SizedBox(height: 8),
                  _buildInput(
                    controller: _waController,
                    hint: '08123456789',
                    primary: primary,
                    prefixIcon:  Icon(Icons.chat_outlined, size: 20, color: Theme.of(context).hintColor),
                    keyboard: TextInputType.phone,
                  ),
                   SizedBox(height: 24),

                  // Condition
                  _buildLabel('Kondisi'),
                   SizedBox(height: 10),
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
                   SizedBox(height: 24),

                  // Category
                  _buildLabel('Kategori'),
                   SizedBox(height: 10),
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
                   SizedBox(height: 24),

                  // Photos
                  _buildLabel('Foto'),
                   SizedBox(height: 10),
                  SizedBox(
                    height: 88,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _totalImageCount + (_totalImageCount < 3 ? 1 : 0),
                      separatorBuilder: (_, __) =>  SizedBox(width: 10),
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
                   SizedBox(height: 24),
                ],
              ),
            ),
          ),
          // Submit button
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                top: BorderSide(color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3)),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding:  EdgeInsets.fromLTRB(24, 10, 24, 16),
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
                        ?  SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                          )
                        :  Text(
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
      style:  TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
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
      style:  TextStyle(
        fontSize: 15,
        color: Theme.of(context).colorScheme.onSurface,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle:  TextStyle(
          color: Theme.of(context).hintColor,
          fontSize: 14,
        ),
        prefixIcon: prefixIcon,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        contentPadding:  EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:  BorderSide(color: Theme.of(context).dividerColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:  BorderSide(color: Theme.of(context).dividerColor),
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
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child:  Icon(Icons.image_outlined, color: Theme.of(context).hintColor),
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
              decoration:  BoxDecoration(color: Colors.black87, shape: BoxShape.circle),
              child:  Icon(Icons.close, size: 12, color: Colors.white),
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
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    child:  SizedBox(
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
              decoration:  BoxDecoration(color: Colors.black87, shape: BoxShape.circle),
              child:  Icon(Icons.close, size: 12, color: Colors.white),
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

   _OptionChip({required this.label, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgUnselected = isDark
        ? Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
        :  Color(0xFFE2E8F0).withValues(alpha: 0.5);
    final borderUnselected = isDark
        ? Theme.of(context).dividerColor.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration:  Duration(milliseconds: 200),
        padding:  EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.12)
              : bgUnselected,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.4)
                : borderUnselected,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? AppColors.primary : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _PhotoAddBox extends StatelessWidget {
  final VoidCallback onTap;

   _PhotoAddBox({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              size: 26,
              color: Theme.of(context).hintColor.withValues(alpha: 0.7),
            ),
             SizedBox(height: 4),
            Text(
              'Tambah',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).hintColor.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
