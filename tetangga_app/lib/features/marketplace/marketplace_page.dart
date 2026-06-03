import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/features/marketplace/my_items_page.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';
import 'package:tetangga_app/shell/widgets/ambient_background.dart';

/// Community Marketplace page — browse and sell items (dark premium theme).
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

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filteredItems = filteredItems.where((i) {
        final title = (i['title'] as String? ?? '').toLowerCase();
        final desc = (i['description'] as String? ?? '').toLowerCase();
        return title.contains(q) || desc.contains(q);
      }).toList();
    }

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          title: const Text(
            'Marketplace',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          leading: const SizedBox.shrink(),
          actions: [
            IconButton(
              icon: const Icon(Icons.inventory_2_outlined,
                  color: AppColors.textPrimary),
              tooltip: 'Dagangan Saya',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MyItemsPage()),
                );
              },
            ),
          ],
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
            // Search
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Container(
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: TextField(
                  controller: _searchController,
                  style: const TextStyle(
                      fontSize: 14, color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Cari barang...',
                    hintStyle: TextStyle(
                        fontSize: 14,
                        color: AppColors.textTertiary.withValues(alpha: 0.7)),
                    prefixIcon: const Icon(Icons.search,
                        size: 20, color: AppColors.textTertiary),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close,
                                size: 18, color: AppColors.textTertiary),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding:
                        const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onChanged: (value) =>
                      setState(() => _searchQuery = value.trim()),
                ),
              ),
            ),
            // Category chips
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                itemCount: _categories.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  if (i == 0) {
                    final isSelected = _filterCategory == null;
                    return _CategoryChip(
                      label: 'Semua',
                      isSelected: isSelected,
                      onTap: () => setState(() => _filterCategory = null),
                    );
                  }
                  final cat = _categories[i - 1];
                  final isSelected = _filterCategory == cat;
                  return _CategoryChip(
                    label: cat,
                    isSelected: isSelected,
                    onTap: () => setState(() => _filterCategory = cat),
                  );
                },
              ),
            ),
            // Items grid
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    )
                  : filteredItems.isEmpty
                      ? _EmptyMarketplace()
                      : RefreshIndicator(
                          onRefresh: _loadItems,
                          color: AppColors.primary,
                          backgroundColor: AppColors.surface,
                          child: GridView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.all(16),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 0.7,
                            ),
                            itemCount: filteredItems.length +
                                (_hasMore ? 1 : 0),
                            itemBuilder: (_, i) {
                              if (i >= filteredItems.length) {
                                return const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(16),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                );
                              }
                              return _ItemCard(
                                item: filteredItems[i],
                                onTap: () => _showItemDetail(filteredItems[i]),
                              );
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
          elevation: 6,
          child: const Icon(Icons.add, color: Colors.white, size: 28),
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
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (_, scrollController) => ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: AppColors.background,
            child: SingleChildScrollView(
              controller: scrollController,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 8),
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  // Image
                  if (images.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: 4 / 3,
                        child: Image.network(
                          images[0],
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: AppColors.surfaceVariant,
                            child: const Center(
                              child: Icon(Icons.image,
                                  size: 48, color: AppColors.textTertiary),
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _formatPrice(price),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color:
                                      Colors.white.withValues(alpha: 0.08),
                                ),
                              ),
                              child: Text(
                                _conditionLabel(condition),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            description,
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.textPrimary
                                  .withValues(alpha: 0.85),
                              height: 1.6,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.surfaceVariant,
                                border: Border.all(
                                  color: AppColors.primary
                                      .withValues(alpha: 0.25),
                                  width: 2,
                                ),
                              ),
                              child: const Icon(Icons.person,
                                  size: 16,
                                  color: AppColors.textTertiary),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sellerName,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  sellerUnit,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textTertiary
                                        .withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: FilledButton.icon(
                            onPressed: () {
                              if (whatsapp != null &&
                                  whatsapp.isNotEmpty) {
                                _openWhatsApp(
                                  whatsapp,
                                  'Halo, saya tertarik dengan "$title" yang dijual di Tetangga App',
                                );
                              } else {
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(const SnackBar(
                                  content: Text(
                                      'Penjual belum set nomor WA'),
                                  behavior: SnackBarBehavior.floating,
                                ));
                              }
                            },
                            icon: const Icon(Icons.chat, size: 20),
                            label: const Text('Hubungi via WhatsApp'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 0,
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openWhatsApp(String number, String message) async {
    var phone = number.replaceAll(RegExp(r'[^\d+]'), '');
    if (phone.startsWith('0')) phone = '62${phone.substring(1)}';
    if (!phone.startsWith('+')) phone = '+$phone';

    final url = Uri.parse(
        'https://wa.me/${phone.replaceAll('+', '')}?text=${Uri.encodeComponent(message)}');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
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
    case 'baru':
      return 'Baru';
    case 'seperti_baru':
      return 'Seperti Baru';
    case 'bekas_bagus':
      return 'Bekas Bagus';
    default:
      return 'Bekas';
  }
}

// ─── Empty state ───
class _EmptyMarketplace extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 32),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.storefront_outlined,
              size: 56,
              color: AppColors.textTertiary.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            const Text(
              'Belum ada barang',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Jadilah yang pertama berjualan!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Category chip ───
class _CategoryChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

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

// ─── Item card ───
class _ItemCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final VoidCallback onTap;

  const _ItemCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final title = item['title'] as String;
    final price = item['price'] as int;
    final images = List<String>.from(item['images'] ?? []);
    final profile = item['profiles'] as Map<String, dynamic>?;
    final sellerName = profile?['display_name'] as String? ?? 'Anonim';
    final status = item['status'] as String? ?? 'tersedia';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 16,
              spreadRadius: -4,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image
            Expanded(
              flex: 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: AppColors.surfaceVariant,
                    child: images.isNotEmpty
                        ? Image.network(
                            images[0],
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Center(
                              child: Icon(
                                Icons.image_outlined,
                                color: AppColors.textTertiary,
                              ),
                            ),
                          )
                        : const Center(
                            child: Icon(
                              Icons.storefront_outlined,
                              size: 32,
                              color: AppColors.textTertiary,
                            ),
                          ),
                  ),
                  if (status != 'tersedia')
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: status == 'dipesan'
                              ? AppColors.warning
                              : AppColors.textTertiary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          status == 'dipesan' ? 'Dipesan' : 'Terjual',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Info
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatPrice(price),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      sellerName,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textTertiary.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Create item page
// ═══════════════════════════════════════════════════════════════════════════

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
    } catch (_) {}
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
    if (_titleController.text.trim().isEmpty ||
        _priceController.text.trim().isEmpty) {
      _showError('Nama barang dan harga wajib diisi');
      return;
    }
    setState(() => _isSubmitting = true);

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile =
          await client.from('profiles').select('tenant_id').eq('id', userId).single();

      List<String> imageUrls = [];
      for (final img in _images) {
        final bytes = await img.readAsBytes();
        final ext = img.name.split('.').last;
        final path =
            'marketplace/$userId/${DateTime.now().millisecondsSinceEpoch}_${imageUrls.length}.$ext';
        await client.storage
            .from('post-images')
            .uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
        imageUrls
            .add(client.storage.from('post-images').getPublicUrl(path));
      }

      final price = int.tryParse(
              _priceController.text.replaceAll(RegExp(r'[^\d]'), '')) ??
          0;

      await client.from('marketplace_items').insert({
        'tenant_id': profile['tenant_id'],
        'seller_id': userId,
        'title': _titleController.text.trim(),
        'description': _descController.text.trim().isNotEmpty
            ? _descController.text.trim()
            : null,
        'price': price,
        'images': imageUrls,
        'category': _category,
        'condition': _condition,
        'whatsapp_number': _waController.text.trim().isNotEmpty
            ? _waController.text.trim()
            : null,
      });

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _showError('Gagal: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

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
          'Jual Barang',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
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
                    inputFormatters: [
                      ThousandsSeparatorFormatter(),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _buildLabel('Deskripsi (opsional)'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _descController,
                    hint:
                        'Ceritakan kondisi barang, ukuran, warna, dll.',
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
                    children: ['baru', 'seperti_baru', 'bekas_bagus', 'bekas']
                        .map((c) {
                      final isSelected = _condition == c;
                      final labels = {
                        'baru': 'Baru',
                        'seperti_baru': 'Seperti Baru',
                        'bekas_bagus': 'Bekas Bagus',
                        'bekas': 'Bekas',
                      };
                      return _OptionChip(
                        label: labels[c]!,
                        isSelected: isSelected,
                        onTap: () => setState(() => _condition = c),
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
                    children: [
                      'elektronik',
                      'furniture',
                      'pakaian',
                      'mainan',
                      'dapur',
                      'otomotif',
                      'lainnya',
                    ].map((c) {
                      final isSelected = _category == c;
                      return _OptionChip(
                        label: c,
                        isSelected: isSelected,
                        onTap: () => setState(() => _category = c),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                  // Photos
                  _buildPhotoSection(),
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
                top: BorderSide(
                  color: AppColors.surfaceVariant.withValues(alpha: 0.3),
                ),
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
                      disabledBackgroundColor:
                          primary.withValues(alpha: 0.35),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Pasang Iklan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 0.3,
                            ),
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
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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

  Widget _buildPhotoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel('Foto'),
        const SizedBox(height: 10),
        SizedBox(
          height: 88,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount:
                _images.length + (_images.length < 3 ? 1 : 0),
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              if (i == _images.length) {
                return _PhotoAddBox(onTap: _pickPhotos);
              }
              return _PhotoThumb(
                image: _images[i],
                onRemove: () => setState(() => _images.removeAt(i)),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _pickPhotos() async {
    if (_images.length >= 3) return;
    final imgs = await showMultiImageSourcePicker(
      context,
      maxImages: 3 - _images.length,
    );
    if (imgs.isNotEmpty) {
      setState(() => _images.addAll(imgs.take(3 - _images.length)));
    }
  }
}

// ─── Chips ───
class _OptionChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _OptionChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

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

class _PhotoThumb extends StatelessWidget {
  final XFile image;
  final VoidCallback onRemove;

  const _PhotoThumb({required this.image, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: FutureBuilder<Uint8List>(
            future: image.readAsBytes(),
            builder: (_, snap) {
              if (snap.hasData) {
                return Image.memory(
                  snap.data!,
                  width: 88,
                  height: 88,
                  fit: BoxFit.cover,
                );
              }
              return Container(
                width: 88,
                height: 88,
                color: AppColors.surfaceVariant,
              );
            },
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(
                color: Colors.black87,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.close,
                size: 13,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Price input helpers
// ---------------------------------------------------------------------------

class ThousandsSeparatorFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) return TextEditingValue.empty;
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
  final fixed = value.toStringAsFixed(2);
  final trimmed = fixed
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
  return trimmed.replaceAll('.', ',');
}
