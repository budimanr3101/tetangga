import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/features/marketplace/my_items_page.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Community Marketplace page — browse and sell items.
class MarketplacePage extends StatefulWidget {
  const MarketplacePage({super.key});

  @override
  State<MarketplacePage> createState() => _MarketplacePageState();
}

class _MarketplacePageState extends State<MarketplacePage> {
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;
  String? _filterCategory;
  String _searchQuery = '';
  final _searchController = TextEditingController();

  final _categories = ['elektronik', 'furniture', 'pakaian', 'mainan', 'dapur', 'otomotif', 'lainnya'];
  final _scrollController = ScrollController();
  bool _hasMore = true;
  bool _isLoadingMore = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadItems();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _loadItems() async {
    try {
      final response = await Supabase.instance.client
          .from('marketplace_items')
          .select('*, profiles!seller_id(display_name, unit_label, avatar_url)')
          .inFilter('status', ['tersedia', 'dipesan'])
          .order('created_at', ascending: false)
          .limit(30);
      if (mounted) {
        final list = List<Map<String, dynamic>>.from(response);
        setState(() {
          _items = list;
          _isLoading = false;
          _hasMore = list.length >= 30;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore || _items.isEmpty) return;
    _isLoadingMore = true;

    try {
      final lastItem = _items.last;
      final lastCreatedAt = lastItem['created_at'] as String;

      final response = await Supabase.instance.client
          .from('marketplace_items')
          .select('*, profiles!seller_id(display_name, unit_label, avatar_url)')
          .inFilter('status', ['tersedia', 'dipesan'])
          .lt('created_at', lastCreatedAt)
          .order('created_at', ascending: false)
          .limit(30);

      if (mounted) {
        final list = List<Map<String, dynamic>>.from(response);
        setState(() {
          _items.addAll(list);
          _hasMore = list.length >= 30;
        });
      }
    } catch (_) {}
    _isLoadingMore = false;
  }

  @override
  Widget build(BuildContext context) {
    var filteredItems = _filterCategory == null
        ? _items
        : _items.where((i) => i['category'] == _filterCategory).toList();

    // Apply search filter
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filteredItems = filteredItems.where((i) {
        final title = (i['title'] as String? ?? '').toLowerCase();
        final desc = (i['description'] as String? ?? '').toLowerCase();
        return title.contains(q) || desc.contains(q);
      }).toList();
    }

    return Scaffold(
      
      appBar: AppBar(
        title: const Text('Marketplace'),
        actions: [
          IconButton(
            icon: const Icon(Icons.inventory_2_outlined),
            tooltip: 'Dagangan Saya',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const MyItemsPage()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                controller: _searchController,
                style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Cari barang...',
                  hintStyle: const TextStyle(fontSize: 14, color: AppColors.textTertiary),
                  prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.textTertiary),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close, size: 18, color: AppColors.textTertiary),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onChanged: (value) => setState(() => _searchQuery = value.trim()),
              ),
            ),
          ),
          // Category filter
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _categories.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                if (i == 0) {
                  final isSelected = _filterCategory == null;
                  return _filterChip('Semua', isSelected, () => setState(() => _filterCategory = null));
                }
                final cat = _categories[i - 1];
                final isSelected = _filterCategory == cat;
                return _filterChip(cat, isSelected, () => setState(() => _filterCategory = cat));
              },
            ),
          ),
          // Items grid
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                : filteredItems.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.storefront_outlined, size: 48, color: AppColors.textTertiary),
                            SizedBox(height: 8),
                            Text('Belum ada barang', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                            SizedBox(height: 4),
                            Text('Jual barang pertama!', style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadItems,
                        color: AppColors.primary,
                        child: GridView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(16),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.72,
                          ),
                          itemCount: filteredItems.length + (_hasMore ? 1 : 0),
                          itemBuilder: (_, i) {
                            if (i >= filteredItems.length) {
                              return const Center(child: Padding(
                                padding: EdgeInsets.all(16),
                                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                              ));
                            }
                            return _buildItemCard(filteredItems[i]);
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => const _CreateItemPage()),
          );
          if (result == true) _loadItems();
        },
        backgroundColor: AppColors.primary,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white, size: 28),
      ),
    );
  }

  Widget _filterChip(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? AppColors.primary : AppColors.border),
        ),
        child: Text(label, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400, color: isSelected ? AppColors.primary : AppColors.textSecondary)),
      ),
    );
  }

  Widget _buildItemCard(Map<String, dynamic> item) {
    final title = item['title'] as String;
    final price = item['price'] as int;
    final images = List<String>.from(item['images'] ?? []);
    final profile = item['profiles'] as Map<String, dynamic>?;
    final sellerName = profile?['display_name'] as String? ?? 'Anonim';
    final status = item['status'] as String? ?? 'tersedia';

    return GestureDetector(
      onTap: () => _showItemDetail(item),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image with status badge
            Expanded(
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                    child: Container(
                      width: double.infinity,
                      color: AppColors.surfaceVariant,
                      child: images.isNotEmpty
                          ? Image.network(images[0], fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.image_outlined, color: AppColors.textTertiary)))
                          : const Center(child: Icon(Icons.storefront_outlined, size: 32, color: AppColors.textTertiary)),
                    ),
                  ),
                  if (status != 'tersedia')
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: status == 'dipesan' ? AppColors.warning : AppColors.textTertiary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          status == 'dipesan' ? 'Dipesan' : 'Terjual',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Info
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(_formatPrice(price), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primary)),
                  const SizedBox(height: 4),
                  Text(sellerName, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showItemDetail(Map<String, dynamic> item) {
    final title = item['title'] as String;
    final description = item['description'] as String? ?? '';
    final price = item['price'] as int;
    final images = List<String>.from(item['images'] ?? []);
    final condition = item['condition'] as String;
    final profile = item['profiles'] as Map<String, dynamic>?;
    final sellerName = profile?['display_name'] as String? ?? 'Anonim';
    final sellerUnit = profile?['unit_label'] as String? ?? '';
    final whatsapp = item['whatsapp_number'] as String?;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (_, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 16),
              if (images.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: Image.network(images[0], fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: AppColors.surfaceVariant)),
                  ),
                ),
              const SizedBox(height: 16),
              Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              Text(_formatPrice(price), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primary)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(6)),
                    child: Text(_conditionLabel(condition), style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ),
                ],
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(description, style: const TextStyle(fontSize: 14, color: AppColors.textPrimary, height: 1.5)),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Text('$sellerName · $sellerUnit', style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                ],
              ),
              const SizedBox(height: 24),
              // Contact button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: () {
                    if (whatsapp != null && whatsapp.isNotEmpty) {
                      _openWhatsApp(whatsapp, 'Halo, saya tertarik dengan "$title" yang dijual di Tetangga App');
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Penjual belum set nomor WA'), behavior: SnackBarBehavior.floating));
                    }
                  },
                  icon: const Icon(Icons.chat, size: 18),
                  label: const Text('Hubungi via WhatsApp'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openWhatsApp(String number, String message) async {
    // Normalize number
    var phone = number.replaceAll(RegExp(r'[^\d+]'), '');
    if (phone.startsWith('0')) phone = '62${phone.substring(1)}';
    if (!phone.startsWith('+')) phone = '+$phone';

    final url = Uri.parse('https://wa.me/${phone.replaceAll('+', '')}?text=${Uri.encodeComponent(message)}');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  String _formatPrice(int price) {
    final str = price.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return 'Rp $buffer';
  }

  String _conditionLabel(String condition) {
    switch (condition) {
      case 'baru': return 'Baru';
      case 'seperti_baru': return 'Seperti Baru';
      case 'bekas_bagus': return 'Bekas Bagus';
      default: return 'Bekas';
    }
  }
}

/// Create marketplace item page.
class _CreateItemPage extends StatefulWidget {
  const _CreateItemPage();

  @override
  State<_CreateItemPage> createState() => _CreateItemPageState();
}

class _CreateItemPageState extends State<_CreateItemPage> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _priceController = TextEditingController();
  final _waController = TextEditingController();
  String _category = 'lainnya';
  String _condition = 'bekas_bagus';
  final List<XFile> _images = [];
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _prefillWhatsAppFromProfile();
  }

  /// Pre-fill the WhatsApp field with the logged-in user's phone number so the
  /// seller doesn't have to retype it every time. Field stays editable in case
  /// the seller wants to use a different contact number for this listing.
  Future<void> _prefillWhatsAppFromProfile() async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) return;
      final profile = await client
          .from('profiles')
          .select('phone')
          .eq('id', user.id)
          .maybeSingle();
      final phone = profile?['phone'] as String?;
      if (!mounted) return;
      if (phone != null && phone.isNotEmpty && _waController.text.isEmpty) {
        _waController.text = phone;
      }
    } catch (_) {
      // Silent fail — user can still type the number manually.
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _priceController.dispose();
    _waController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_titleController.text.trim().isEmpty || _priceController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nama barang dan harga wajib diisi'), behavior: SnackBarBehavior.floating));
      return;
    }
    setState(() => _isSubmitting = true);

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();

      List<String> imageUrls = [];
      for (final img in _images) {
        final bytes = await img.readAsBytes();
        final ext = img.name.split('.').last;
        final path = 'marketplace/$userId/${DateTime.now().millisecondsSinceEpoch}_${imageUrls.length}.$ext';
        await client.storage.from('post-images').uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
        imageUrls.add(client.storage.from('post-images').getPublicUrl(path));
      }

      final price = int.tryParse(_priceController.text.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;

      await client.from('marketplace_items').insert({
        'tenant_id': profile['tenant_id'],
        'seller_id': userId,
        'title': _titleController.text.trim(),
        'description': _descController.text.trim().isNotEmpty ? _descController.text.trim() : null,
        'price': price,
        'images': imageUrls,
        'category': _category,
        'condition': _condition,
        'whatsapp_number': _waController.text.trim().isNotEmpty ? _waController.text.trim() : null,
      });

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(title: const Text('Jual Barang')),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(controller: _titleController, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Nama Barang', hintText: 'Sofa L bekas')),
                  const SizedBox(height: 12),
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
                  const SizedBox(height: 12),
                  TextField(controller: _descController, maxLines: 3, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Deskripsi (opsional)', hintText: 'Kondisi 90%, baru pakai 6 bulan')),
                  const SizedBox(height: 12),
                  TextField(controller: _waController, keyboardType: TextInputType.phone, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Nomor WhatsApp', hintText: '08123456789', prefixIcon: Icon(Icons.chat, size: 20))),
                  const SizedBox(height: 16),
                  // Condition
                  const Text('Kondisi', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: ['baru', 'seperti_baru', 'bekas_bagus', 'bekas'].map((c) {
                    final isSelected = _condition == c;
                    final labels = {'baru': 'Baru', 'seperti_baru': 'Seperti Baru', 'bekas_bagus': 'Bekas Bagus', 'bekas': 'Bekas'};
                    return GestureDetector(
                      onTap: () => setState(() => _condition = c),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: isSelected ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent, borderRadius: BorderRadius.circular(16), border: Border.all(color: isSelected ? AppColors.primary : AppColors.border)),
                        child: Text(labels[c]!, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400, color: isSelected ? AppColors.primary : AppColors.textSecondary)),
                      ),
                    );
                  }).toList()),
                  const SizedBox(height: 16),
                  // Category
                  const Text('Kategori', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: ['elektronik', 'furniture', 'pakaian', 'mainan', 'dapur', 'otomotif', 'lainnya'].map((c) {
                    final isSelected = _category == c;
                    return GestureDetector(
                      onTap: () => setState(() => _category = c),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: isSelected ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent, borderRadius: BorderRadius.circular(16), border: Border.all(color: isSelected ? AppColors.primary : AppColors.border)),
                        child: Text(c, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400, color: isSelected ? AppColors.primary : AppColors.textSecondary)),
                      ),
                    );
                  }).toList()),
                  const SizedBox(height: 16),
                  // Photos
                  GestureDetector(
                    onTap: () async {
                      if (_images.length >= 3) return;
                      final imgs = await showMultiImageSourcePicker(context, maxImages: 3 - _images.length);
                      setState(() => _images.addAll(imgs.take(3 - _images.length)));
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.camera_alt_outlined, size: 20, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text(_images.isEmpty ? 'Tambah Foto' : '${_images.length}/3 foto', style: const TextStyle(fontSize: 14, color: AppColors.primary, fontWeight: FontWeight.w500)),
                      ]),
                    ),
                  ),
                  if (_images.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 80,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _images.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) => Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: FutureBuilder<Uint8List>(
                                future: _images[i].readAsBytes(),
                                builder: (_, snap) => snap.hasData
                                    ? Image.memory(snap.data!, width: 80, height: 80, fit: BoxFit.cover)
                                    : Container(width: 80, height: 80, color: AppColors.surfaceVariant),
                              ),
                            ),
                            Positioned(top: 2, right: 2, child: GestureDetector(
                              onTap: () => setState(() => _images.removeAt(i)),
                              child: Container(width: 20, height: 20, decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle), child: const Icon(Icons.close, size: 12, color: Colors.white)),
                            )),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Pasang Iklan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


// ---------------------------------------------------------------------------
// Price input helpers
// ---------------------------------------------------------------------------

/// Formats raw digits into Indonesian thousands-separated form ("1500000" →
/// "1.500.000") while the user types. Strips any non-digit input first so the
/// formatter is safe even if it's stacked behind a digits-only filter.
class ThousandsSeparatorFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) {
      return TextEditingValue.empty;
    }
    final formatted = digits.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]}.',
    );
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Returns a human-friendly label for the magnitude of an amount so the user
/// can sanity-check whether they typed thousands, ten-thousands, etc. Returns
/// null when there's nothing to show (empty input or zero).
String? _priceHelperText(String text) {
  final digits = text.replaceAll(RegExp(r'[^\d]'), '');
  if (digits.isEmpty) return null;
  final value = int.tryParse(digits);
  if (value == null || value == 0) return null;
  if (value >= 1000000000) {
    final billions = value / 1000000000;
    return 'Rp ${_trimZeros(billions)} miliar';
  }
  if (value >= 1000000) {
    final millions = value / 1000000;
    return 'Rp ${_trimZeros(millions)} juta';
  }
  if (value >= 1000) {
    final thousands = value / 1000;
    return 'Rp ${_trimZeros(thousands)} ribu';
  }
  return 'Rp $value';
}

String _trimZeros(double value) {
  // Show up to 2 decimals but trim trailing zeros so 1.50 → "1,5", 2.00 → "2".
  final fixed = value.toStringAsFixed(2);
  final trimmed = fixed
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
  return trimmed.replaceAll('.', ',');
}
