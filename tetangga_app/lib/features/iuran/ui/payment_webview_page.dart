import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:tetangga_app/features/iuran/data/payment_gateway_service.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

class PaymentWebViewPage extends StatefulWidget {
  final List<PaymentBill> bills;
  final int year;
  final int month;

   PaymentWebViewPage({
    super.key,
    required this.bills,
    required this.year,
    required this.month,
  }) : assert(bills.length > 0, 'At least one bill required');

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

class PaymentBill {
  final String categoryId;
  final String categoryName;
  final int amount;

   PaymentBill({
    required this.categoryId,
    required this.categoryName,
    required this.amount,
  });
}

class _PaymentWebViewPageState extends State<PaymentWebViewPage>
    with WidgetsBindingObserver {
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
    if (state == AppLifecycleState.resumed &&
        _orderId != null &&
        _phase == _PaymentPhase.waitingPayment) {
      _checkPaymentStatus();
    }
  }

  String get _monthName {
  final months = [
      '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    return months[widget.month];
  }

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
    _pollTimer = Timer.periodic( Duration(seconds: 4), (_) {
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
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title:  Text(
          'Bayar Iuran',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurface,
            letterSpacing: 0.2,
          ),
        ),
        iconTheme:  IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        leading: IconButton(
          icon:  Icon(Icons.close),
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

  // ─── Phase: Summary ───────────────────────────────────────────────────────

  Widget _buildSummaryPhase() {
    final bills = widget.bills;
    final isMulti = bills.length > 1;

    return Padding(
      padding:  EdgeInsets.all(20),
      child: Column(
        children: [
           SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding:  EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child:  Icon(Icons.receipt_long,
                      size: 28, color: AppColors.primary),
                ),
                 SizedBox(height: 16),
                Text(
                  isMulti ? '${bills.length} Tagihan Iuran' : 'Tagihan Iuran',
                  style:  TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                 SizedBox(height: 4),
                Text(
                  _formattedAmount,
                  style:  TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onSurface,
                      letterSpacing: -1),
                ),
                 SizedBox(height: 4),
                Text(
                  '$_monthName ${widget.year}',
                  style:  TextStyle(
                      fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                 SizedBox(height: 20),
                if (isMulti) ...[
                  ...bills.map((bill) => Padding(
                        padding:  EdgeInsets.only(bottom: 10),
                        child: _detailRow(
                          bill.categoryName,
                          'Rp ${bill.amount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}',
                        ),
                      )),
                  Divider(
                      height: 1, color: Theme.of(context).dividerColor.withValues(alpha: 0.6)),
                   SizedBox(height: 10),
                  _detailRow('Total', _formattedAmount, isBold: true),
                   SizedBox(height: 10),
                  _detailRow('Batas Waktu', '24 jam setelah dibuat'),
                ] else ...[
                  _detailRow('Kategori', bills.first.categoryName),
                   SizedBox(height: 10),
                  _detailRow('Periode', '$_monthName ${widget.year}'),
                   SizedBox(height: 10),
                  _detailRow('Batas Waktu', '24 jam setelah dibuat'),
                ],
              ],
            ),
          ),
           SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding:  EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                 Text(
                  'Metode Pembayaran',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface),
                ),
                 SizedBox(height: 10),
                Wrap(
                  spacing: 8,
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
           Spacer(),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _initiatePayment,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child:  Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Bayar Sekarang',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
           SizedBox(height: 8),
           Text(
            'Pembayaran diproses secara aman oleh Midtrans',
            style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ─── Phase: Creating ──────────────────────────────────────────────────────

  Widget _buildCreatingPhase() {
    return  Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
                strokeWidth: 2.5, color: AppColors.primary),
          ),
          SizedBox(height: 20),
          Text(
            'Menyiapkan pembayaran...',
            style: TextStyle(
                fontSize: 15, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  // ─── Phase: Waiting ───────────────────────────────────────────────────────

  Widget _buildWaitingPhase() {
    return Padding(
      padding:  EdgeInsets.all(20),
      child: Column(
        children: [
           Spacer(),
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.secondary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child:  Icon(Icons.hourglass_top,
                size: 36, color: AppColors.secondary),
          ),
           SizedBox(height: 24),
           Text(
            'Menunggu Pembayaran',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface),
          ),
           SizedBox(height: 8),
           Text(
            'Selesaikan pembayaran di browser.\nHalaman ini akan otomatis update.',
            style: TextStyle(
                fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.5),
            textAlign: TextAlign.center,
          ),
           SizedBox(height: 24),
          Container(
            padding:  EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Text(
              _formattedAmount,
              style:  TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary),
            ),
          ),
           Spacer(),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: () async {
                if (_redirectUrl != null) {
                  final url = Uri.parse(_redirectUrl!);
                  await launchUrl(url, mode: LaunchMode.externalApplication);
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              icon:  Icon(Icons.open_in_browser, size: 18),
              label:  Text('Buka Halaman Pembayaran',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
           SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton(
              onPressed: _checkPaymentStatus,
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onSurface,
                side: BorderSide(color: Theme.of(context).dividerColor),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
              child:  Text(
                'Cek Status',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ),
           SizedBox(height: 12),
          GestureDetector(
            onTap: () => Navigator.of(context).pop(false),
            child:  Text(
              'Batalkan',
              style: TextStyle(fontSize: 14, color: Theme.of(context).hintColor),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Phase: Success ───────────────────────────────────────────────────────

  Widget _buildSuccessPhase() {
    return Padding(
      padding:  EdgeInsets.all(20),
      child: Column(
        children: [
           Spacer(),
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child:  Icon(Icons.check_circle,
                size: 48, color: AppColors.success),
          ),
           SizedBox(height: 24),
           Text(
            'Pembayaran Berhasil!',
            style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface),
          ),
           SizedBox(height: 8),
          Text(
            widget.bills.length == 1
                ? '${widget.bills.first.categoryName} — $_monthName ${widget.year}'
                : '${widget.bills.length} tagihan — $_monthName ${widget.year}',
            style:  TextStyle(
                fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
           SizedBox(height: 4),
          Text(
            _formattedAmount,
            style:  TextStyle(
                fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.success),
          ),
           SizedBox(height: 24),
          Container(
            padding:  EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
            ),
            child:  Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: AppColors.success),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Status iuran Anda telah otomatis diperbarui menjadi Lunas.',
                    style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.4),
                  ),
                ),
              ],
            ),
          ),
           Spacer(),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child:  Text('Kembali ke Iuran',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Phase: Failed ────────────────────────────────────────────────────────

  Widget _buildFailedPhase() {
    return Padding(
      padding:  EdgeInsets.all(20),
      child: Column(
        children: [
           Spacer(),
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child:  Icon(Icons.cancel,
                size: 40, color: AppColors.error),
          ),
           SizedBox(height: 24),
           Text(
            'Pembayaran Gagal',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface),
          ),
           SizedBox(height: 8),
          Text(
            _errorMessage ?? 'Terjadi kesalahan',
            style:  TextStyle(
                fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
           Spacer(),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: () {
                setState(() => _phase = _PaymentPhase.summary);
                _orderId = null;
                _redirectUrl = null;
                _errorMessage = null;
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child:  Text('Coba Lagi',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
           SizedBox(height: 12),
          GestureDetector(
            onTap: () => Navigator.of(context).pop(false),
            child:  Text(
              'Kembali',
              style: TextStyle(fontSize: 14, color: Theme.of(context).hintColor),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Phase: Error ─────────────────────────────────────────────────────────

  Widget _buildErrorPhase() {
    return Padding(
      padding:  EdgeInsets.all(20),
      child: Column(
        children: [
           Spacer(),
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child:  Icon(Icons.error_outline,
                size: 40, color: AppColors.error),
          ),
           SizedBox(height: 24),
           Text(
            'Terjadi Kesalahan',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface),
          ),
           SizedBox(height: 8),
          Text(
            _errorMessage ?? 'Tidak dapat memproses pembayaran saat ini',
            style:  TextStyle(
                fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
           Spacer(),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _initiatePayment,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child:  Text('Coba Lagi',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
           SizedBox(height: 12),
          GestureDetector(
            onTap: () => Navigator.of(context).pop(false),
            child:  Text(
              'Kembali',
              style: TextStyle(fontSize: 14, color: Theme.of(context).hintColor),
            ),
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
            color: isBold ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _methodChip(String label) {
    return Container(
      padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Text(label,
          style:  TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.onSurfaceVariant)),
    );
  }
}

enum _PaymentPhase {
  summary,
  creating,
  waitingPayment,
  success,
  failed,
  error,
}
