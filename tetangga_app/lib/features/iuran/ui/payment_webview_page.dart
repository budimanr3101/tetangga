import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:tetangga_app/features/iuran/data/payment_gateway_service.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Payment page that handles the Midtrans payment flow.
///
/// Flow:
/// 1. Shows payment summary (one or more bills bundled in a single transaction)
/// 2. User taps "Bayar Sekarang"
/// 3. Creates Midtrans transaction → opens payment page in browser
/// 4. Polls for payment completion
/// 5. Shows success/failure state
class PaymentWebViewPage extends StatefulWidget {
  /// All bills to settle in this single Midtrans transaction. The total
  /// amount is the sum of `bills[i].amount`. Must contain at least one bill.
  final List<PaymentBill> bills;

  /// Year of the period being paid (used for display only — assumed same
  /// across all bills in this transaction).
  final int year;

  /// Month of the period being paid (used for display only — assumed same
  /// across all bills in this transaction).
  final int month;

  const PaymentWebViewPage({
    super.key,
    required this.bills,
    required this.year,
    required this.month,
  }) : assert(bills.length > 0, 'At least one bill required');

  /// Backward compatible factory for single-bill flows.
  PaymentWebViewPage.single({
    Key? key,
    required String categoryId,
    required String categoryName,
    required int amount,
    required int year,
    required int month,
  }) : this(
          key: key,
          bills: [
            PaymentBill(
              categoryId: categoryId,
              categoryName: categoryName,
              amount: amount,
            ),
          ],
          year: year,
          month: month,
        );

  @override
  State<PaymentWebViewPage> createState() => _PaymentWebViewPageState();
}

/// One bill rendered + paid as part of a (possibly combined) Midtrans transaction.
class PaymentBill {
  final String categoryId;
  final String categoryName;
  final int amount;

  const PaymentBill({
    required this.categoryId,
    required this.categoryName,
    required this.amount,
  });
}

class _PaymentWebViewPageState extends State<PaymentWebViewPage> with WidgetsBindingObserver {
  final _paymentService = PaymentGatewayService(Supabase.instance.client);

  _PaymentPhase _phase = _PaymentPhase.summary;
  String? _orderId;
  String? _redirectUrl;
  String? _errorMessage;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _orderId != null && _phase == _PaymentPhase.waitingPayment) {
      _checkPaymentStatus();
    }
  }

  String get _monthName {
    const months = ['', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
    return months[widget.month];
  }

  /// Sum of all bill amounts bundled in this transaction.
  int get _totalAmount =>
      widget.bills.fold<int>(0, (sum, b) => sum + b.amount);

  String get _formattedAmount {
    return 'Rp ${_totalAmount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
  }

  Future<void> _initiatePayment() async {
    setState(() => _phase = _PaymentPhase.creating);

    try {
      final periodStart = DateTime(widget.year, widget.month, 1);
      final periodEnd = DateTime(widget.year, widget.month + 1, 0);
      final periodStartStr = periodStart.toIso8601String().split('T')[0];
      final periodEndStr = periodEnd.toIso8601String().split('T')[0];

      // Build a single Midtrans transaction with one line item per bill.
      final transaction = await _paymentService.createCombinedPayment(
        items: widget.bills
            .map((b) => BillItem(
                  categoryId: b.categoryId,
                  periodStart: periodStartStr,
                  periodEnd: periodEndStr,
                  amount: b.amount,
                ))
            .toList(),
      );

      _orderId = transaction.orderId;
      _redirectUrl = transaction.redirectUrl;

      // Open payment page in browser
      final url = Uri.parse(transaction.redirectUrl);
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      }

      if (mounted) {
        setState(() => _phase = _PaymentPhase.waitingPayment);
      }

      _startPolling();
    } on PaymentException catch (e) {
      if (mounted) {
        setState(() {
          _phase = _PaymentPhase.error;
          _errorMessage = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _phase = _PaymentPhase.error;
          _errorMessage = 'Gagal membuat pembayaran';
        });
      }
    }
  }

  void _startPolling() {
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      _checkPaymentStatus();
    });
  }

  Future<void> _checkPaymentStatus() async {
    if (_orderId == null) return;

    try {
      final status = await _paymentService.checkStatus(_orderId!);

      if (status == 'settlement') {
        _pollTimer?.cancel();
        if (mounted) setState(() => _phase = _PaymentPhase.success);
      } else if (status == 'expire' || status == 'cancel' || status == 'deny') {
        _pollTimer?.cancel();
        if (mounted) {
          setState(() {
            _phase = _PaymentPhase.failed;
            _errorMessage = status == 'expire'
                ? 'Pembayaran kedaluwarsa. Silakan buat ulang.'
                : status == 'cancel'
                    ? 'Pembayaran dibatalkan.'
                    : 'Pembayaran ditolak oleh sistem.';
          });
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Bayar Iuran'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(_phase == _PaymentPhase.success),
        ),
      ),
      body: SafeArea(
        child: switch (_phase) {
          _PaymentPhase.summary => _buildSummaryPhase(),
          _PaymentPhase.creating => _buildCreatingPhase(),
          _PaymentPhase.waitingPayment => _buildWaitingPhase(),
          _PaymentPhase.success => _buildSuccessPhase(),
          _PaymentPhase.failed => _buildFailedPhase(),
          _PaymentPhase.error => _buildErrorPhase(),
        },
      ),
    );
  }

  // ─── Phase: Summary (initial) ─────────────────────────────────────────────

  Widget _buildSummaryPhase() {
    final bills = widget.bills;
    final isMulti = bills.length > 1;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 16),
          // Invoice card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                // Icon
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.receipt_long, size: 28, color: AppColors.primary),
                ),
                const SizedBox(height: 16),
                Text(
                  isMulti ? '${bills.length} Tagihan Iuran' : 'Tagihan Iuran',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 4),
                Text(
                  _formattedAmount,
                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: AppColors.textPrimary, letterSpacing: -1),
                ),
                const SizedBox(height: 4),
                Text(
                  '$_monthName ${widget.year}',
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),
                if (isMulti) ...[
                  // Per-bill breakdown
                  ...bills.map((bill) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _detailRow(
                          bill.categoryName,
                          'Rp ${bill.amount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}',
                        ),
                      )),
                  const Divider(height: 16, color: AppColors.border),
                  _detailRow('Total', _formattedAmount, isBold: true),
                  const SizedBox(height: 10),
                  _detailRow('Batas Waktu', '24 jam setelah dibuat'),
                ] else ...[
                  // Single-bill detail
                  _detailRow('Kategori', bills.first.categoryName),
                  const SizedBox(height: 10),
                  _detailRow('Periode', '$_monthName ${widget.year}'),
                  const SizedBox(height: 10),
                  _detailRow('Batas Waktu', '24 jam setelah dibuat'),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Payment methods info
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Metode Pembayaran',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _methodChip('QRIS'),
                    _methodChip('GoPay'),
                    _methodChip('ShopeePay'),
                    _methodChip('Transfer Bank'),
                    _methodChip('Alfamart'),
                  ],
                ),
              ],
            ),
          ),
          const Spacer(),
          // Pay button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _initiatePayment,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline, size: 18),
                  SizedBox(width: 8),
                  Text('Bayar Sekarang', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Pembayaran diproses secara aman oleh Midtrans',
            style: TextStyle(fontSize: 11, color: AppColors.textTertiary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ─── Phase: Creating ──────────────────────────────────────────────────────

  Widget _buildCreatingPhase() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
          SizedBox(height: 20),
          Text('Menyiapkan pembayaran...', style: TextStyle(fontSize: 15, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  // ─── Phase: Waiting Payment ───────────────────────────────────────────────

  Widget _buildWaitingPhase() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Spacer(),
          // Animated waiting indicator
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.secondary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.hourglass_top, size: 36, color: AppColors.secondary),
          ),
          const SizedBox(height: 24),
          const Text(
            'Menunggu Pembayaran',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 8),
          const Text(
            'Selesaikan pembayaran di browser.\nHalaman ini akan otomatis update.',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          // Amount reminder
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _formattedAmount,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primary),
            ),
          ),
          const Spacer(),
          // Actions
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: () async {
                if (_redirectUrl != null) {
                  final url = Uri.parse(_redirectUrl!);
                  await launchUrl(url, mode: LaunchMode.externalApplication);
                }
              },
              icon: const Icon(Icons.open_in_browser, size: 18),
              label: const Text('Buka Halaman Pembayaran'),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              onPressed: _checkPaymentStatus,
              child: const Text('Cek Status'),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batalkan', style: TextStyle(color: AppColors.textTertiary)),
          ),
        ],
      ),
    );
  }

  // ─── Phase: Success ───────────────────────────────────────────────────────

  Widget _buildSuccessPhase() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Spacer(),
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_circle, size: 48, color: AppColors.success),
          ),
          const SizedBox(height: 24),
          const Text(
            'Pembayaran Berhasil!',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            widget.bills.length == 1
                ? '${widget.bills.first.categoryName} — $_monthName ${widget.year}'
                : '${widget.bills.length} tagihan — $_monthName ${widget.year}',
            style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            _formattedAmount,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.success),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: AppColors.success),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Status iuran Anda telah otomatis diperbarui menjadi Lunas.',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.success),
              child: const Text('Kembali ke Iuran', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Phase: Failed ────────────────────────────────────────────────────────

  Widget _buildFailedPhase() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Spacer(),
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.cancel, size: 40, color: AppColors.error),
          ),
          const SizedBox(height: 24),
          const Text(
            'Pembayaran Gagal',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            _errorMessage ?? 'Terjadi kesalahan',
            style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              onPressed: () {
                setState(() => _phase = _PaymentPhase.summary);
                _orderId = null;
                _redirectUrl = null;
                _errorMessage = null;
              },
              child: const Text('Coba Lagi'),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Kembali', style: TextStyle(color: AppColors.textTertiary)),
          ),
        ],
      ),
    );
  }

  // ─── Phase: Error ─────────────────────────────────────────────────────────

  Widget _buildErrorPhase() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Spacer(),
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.error_outline, size: 40, color: AppColors.error),
          ),
          const SizedBox(height: 24),
          const Text(
            'Terjadi Kesalahan',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            _errorMessage ?? 'Tidak dapat memproses pembayaran saat ini',
            style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              onPressed: _initiatePayment,
              child: const Text('Coba Lagi'),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Kembali', style: TextStyle(color: AppColors.textTertiary)),
          ),
        ],
      ),
    );
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  Widget _detailRow(String label, String value, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 14 : 13,
            color: isBold ? AppColors.textPrimary : AppColors.textSecondary,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _methodChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
    );
  }
}

enum _PaymentPhase {
  summary,       // Show invoice summary + "Bayar Sekarang" button
  creating,      // Loading: creating Midtrans transaction
  waitingPayment, // Waiting for user to complete payment in browser
  success,       // Payment confirmed
  failed,        // Payment expired/cancelled/denied
  error,         // System error
}
