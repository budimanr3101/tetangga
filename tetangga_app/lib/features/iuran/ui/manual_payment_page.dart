import 'dart:async' show TimeoutException;
import 'dart:io' show SocketException;
import 'dart:math' show Random;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/storage/storage_service.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Manual payment page.
///
/// Shows bank transfer instructions. User uploads proof of transfer image,
/// which is stored in Supabase Storage and recorded via the
/// record-iuran-payments edge function.
class ManualPaymentPage extends StatefulWidget {
  final List<Map<String, dynamic>> bills;
  final int year;
  final int month;

  const ManualPaymentPage({
    super.key,
    required this.bills,
    required this.year,
    required this.month,
  });

  @override
  State<ManualPaymentPage> createState() => _ManualPaymentPageState();
}

class _ManualPaymentPageState extends State<ManualPaymentPage> {
  final ImagePicker _picker = ImagePicker();
  XFile? _pickedImage;
  Uint8List? _imageBytes;
  bool _isLoading = false;


  int get _totalAmount {
    int total = 0;
    for (final bill in widget.bills) {
      final cat = bill['iuran_categories'] as Map<String, dynamic>?;
      total += (cat?['amount'] as int?) ?? 0;
    }
    return total;
  }

  String get _formattedTotal {
    return 'Rp ${_totalAmount.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.')}';
  }

  Future<void> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.camera_alt, color: AppColors.primary),
                title: const Text('Kamera'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
                tileColor: Colors.transparent,
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: AppColors.primary),
                title: const Text('Galeri'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
                tileColor: Colors.transparent,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;

    final image = await _picker.pickImage(source: source, maxWidth: 1200, imageQuality: 85);
    if (image == null) return;

    final bytes = await image.readAsBytes();
    setState(() {
      _pickedImage = image;
      _imageBytes = bytes;
    });
  }

  Future<String?> _uploadProof() async {
    if (_imageBytes == null || _pickedImage == null) return null;

    final client = Supabase.instance.client;
    final userId = client.auth.currentUser!.id;
    final profile = await client
        .from('profiles')
        .select('tenant_id')
        .eq('id', userId)
        .single();
    final tenantId = profile['tenant_id'] as String?;
    if (tenantId == null) return null;

    final ext = _pickedImage!.path.split('.').lastOrNull ?? 'jpg';
    final fileName = 'proof_${userId}_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}.$ext';
    final path = '$tenantId/payment_proofs/$fileName';

    await client.storage.from(StorageBuckets.paymentProofs).uploadBinary(
      path,
      _imageBytes!,
      fileOptions: const FileOptions(contentType: 'image/jpeg'),
    );

    final url = client.storage.from(StorageBuckets.paymentProofs).getPublicUrl(path);
    return url;
  }

  /// Maps any exception thrown during [_submit] to a user-friendly Indonesian
  /// message. The raw `StorageException(...)` string shown previously leaked
  /// internal details ("Bucket not found", status codes, error names) and was
  /// replaced by this helper when bucket `payment-proofs` was first missing.
  String _formatError(Object e) {
    if (e is StorageException) {
      if (e.statusCode == '404') {
        return 'Bucket bukti transfer belum disiapkan. Hubungi admin.';
      }
      return 'Gagal mengunggah bukti transfer. Coba lagi.';
    }
    if (e is SocketException || e is TimeoutException) {
      return 'Koneksi internet terputus. Coba lagi.';
    }
    final raw = e.toString();
    final firstSegment = raw.contains(',') ? raw.split(',').first : raw;
    return 'Terjadi kesalahan: $firstSegment';
  }

  Future<void> _submit() async {
    setState(() => _isLoading = true);

    try {
      debugPrint('🔘 _submit: mulai proses manual payment');

      if (_imageBytes == null) {
        debugPrint('🔘 _submit: _imageBytes null');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Silakan unggah bukti transfer terlebih dahulu.'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        );
        return;
      }

      debugPrint('🔘 _submit: upload proof...');
      final proofUrl = await _uploadProof();
      if (proofUrl == null) throw Exception('Gagal mengunggah bukti transfer.');
      debugPrint('🔘 _submit: proof URL = $proofUrl');

      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client
          .from('profiles')
          .select('tenant_id')
          .eq('id', userId)
          .single();
      final tenantId = profile['tenant_id'] as String?;
      if (tenantId == null) throw Exception('Tenant tidak ditemukan.');

      final periodStart = '${widget.year}-${widget.month.toString().padLeft(2, '0')}-01';
      final periodEnd = '${widget.year}-${widget.month.toString().padLeft(2, '0')}-28';
      final paymentDate = DateTime.now().toIso8601String().split('T')[0];

      final payments = <Map<String, dynamic>>[];
      for (final bill in widget.bills) {
        final cat = bill['iuran_categories'] as Map<String, dynamic>?;
        final catId = bill['category_id'] as String?;
        if (cat == null || catId == null) continue;
        payments.add(<String, dynamic>{
          'tenant_id': tenantId,
          'resident_id': userId,
          'category_id': catId,
          'amount': (cat['amount'] as int?) ?? 0,
          'period_start': periodStart,
          'period_end': periodEnd,
          'payment_date': paymentDate,
          'recorded_by': userId,
          'payment_method': 'manual',
          'proof_image_url': proofUrl,
        });
      }

      if (payments.isEmpty) {
        throw Exception('Tidak ada tagihan yang akan dibayar.');
      }

      debugPrint('🔘 _submit: invok function dengan ${payments.length} payment(s)');
      final response = await client.functions.invoke(
        'record-iuran-payments',
        body: {'payments': payments},
      );

      debugPrint('🔘 _submit: response status = ${response.status}');
      if (response.status != 200) {
        final errorData = response.data is Map
            ? response.data as Map<String, dynamic>?
            : null;
        throw Exception(errorData?['error'] ??
            'Gagal mencatat pembayaran (HTTP ${response.status}).');
      }

      final data = response.data as Map<String, dynamic>?;
      if (data?['success'] != true) {
        throw Exception(data?['error'] ?? 'Gagal mencatat pembayaran.');
      }

      debugPrint('🔘 _submit: sukses, count = ${data?['count']}');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Bukti transfer berhasil dikirim. Menunggu verifikasi admin.'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        );
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) Navigator.of(context).pop(true);
      }
    } catch (e, s) {
      debugPrint('🔘 _submit: ERROR: $e');
      debugPrint('🔘 _submit: STACK: $s');
      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Pembayaran Gagal'),
            content: Text(_formatError(e)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        backgroundColor: cs.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Transfer Manual',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: cs.onSurface,
            letterSpacing: 0.2,
          ),
        ),
        iconTheme: IconThemeData(color: cs.onSurface),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Ringkasan Tagihan ───────────────────────────────────────
              _buildCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ringkasan Tagihan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...widget.bills.map((bill) {
                      final cat = bill['iuran_categories'] as Map<String, dynamic>?;
                      final amount = (cat?['amount'] as int?) ?? 0;
                      final name = cat?['name'] as String? ?? '-';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: cs.onSurface,
                                ),
                              ),
                            ),
                            Text(
                              'Rp ${amount.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.')}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: cs.onSurface,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total (${widget.bills.length} tagihan)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                        Text(
                          _formattedTotal,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Instruksi Bank ──────────────────────────────────────────
              _buildCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.account_balance,
                            color: AppColors.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Bank BCA',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: cs.onSurface,
                                ),
                              ),
                              Text(
                                'a.n. Tetangga App',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '1234567890',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: cs.onSurface,
                              letterSpacing: 1.5,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy, size: 18, color: AppColors.primary),
                            onPressed: () {
                              // TODO: copy to clipboard
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Upload Bukti Transfer ──────────────────────────────────
              _buildCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upload Bukti Transfer',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pastikan bukti transfer terlihat jelas.',
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: _isLoading ? null : _pickImage,
                      child: _pickedImage != null && _imageBytes != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.memory(
                                _imageBytes!,
                                width: double.infinity,
                                height: 220,
                                fit: BoxFit.cover,
                              ),
                            )
                          : Container(
                              width: double.infinity,
                              height: 180,
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Theme.of(context).dividerColor,
                                  width: 1.5,
                                  style: BorderStyle.solid,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 40,
                                    color: cs.onSurfaceVariant,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Tap untuk pilih foto',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── Submit ─────────────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _isLoading ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text(
                          'Konfirmasi Pembayaran',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _isLoading ? null : () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: cs.onSurface,
                    side: BorderSide(color: Theme.of(context).dividerColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    'Batal',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard({required Widget child}) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.5)),
      ),
      child: child,
    );
  }
}
