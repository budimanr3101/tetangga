import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Midtrans payment finish / callback page.
///
/// Handles return from browser/WebView after VA/bank transfer payment.
/// Mobile deep-links and web redirects land here.
/// Reads query params and shows appropriate success/pending/gagal UI.
class PaymentFinishPage extends StatelessWidget {
  const PaymentFinishPage({super.key});

  @override
  Widget build(BuildContext context) {
    final params = GoRouterState.of(context).uri.queryParameters;
    final transactionStatus = params['transaction_status'] ?? '';
    final statusCode = params['status_code'] ?? '';

    final isSuccess =
        transactionStatus == 'settlement' ||
        transactionStatus == 'capture' ||
        statusCode == '200';
    final isPending = transactionStatus == 'pending' || statusCode == '201';
    final isFailed =
        transactionStatus == 'expire' ||
        transactionStatus == 'cancel' ||
        transactionStatus == 'deny' ||
        transactionStatus == 'failure';

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              _buildIcon(isSuccess, isPending, isFailed),
              const SizedBox(height: 24),
              Text(
                _title(isSuccess, isPending, isFailed),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                _subtitle(transactionStatus, statusCode),
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: () => context.go('/iuran'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Kembali ke Iuran',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIcon(bool success, bool pending, bool failed) {
    if (success) {
      return Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.check_circle,
          size: 44,
          color: AppColors.success,
        ),
      );
    }
    if (pending) {
      return Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(
          color: AppColors.secondary.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.hourglass_top,
          size: 44,
          color: AppColors.secondary,
        ),
      );
    }
    return Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.cancel, size: 44, color: AppColors.error),
    );
  }

  String _title(bool success, bool pending, bool failed) {
    if (success) return 'Pembayaran Berhasil';
    if (pending) return 'Menunggu Konfirmasi';
    if (failed) return 'Pembayaran Gagal';
    return 'Status Pembayaran';
  }

  String _subtitle(String transactionStatus, String statusCode) {
    if (transactionStatus == 'settlement') {
      return 'Pembayaran Anda telah berhasil dikonfirmasi.\nStatus iuran otomatis diperbarui menjadi Lunas.';
    }
    if (transactionStatus == 'pending') {
      return 'Pembayaran Anda sedang diproses.\nSilakan kembali ke halaman Iuran untuk memeriksa status terbaru.';
    }
    if (transactionStatus == 'expire') {
      return 'Waktu pembayaran telah habis.\nSilakan buat tagihan ulang.';
    }
    if (transactionStatus == 'cancel') {
      return 'Pembayaran dibatalkan.';
    }
    if (transactionStatus == 'deny') {
      return 'Pembayaran ditolak oleh sistem.';
    }
    if (statusCode == '200') {
      return 'Pembayaran berhasil.';
    }
    return 'Silakan kembali ke halaman Iuran untuk melihat status pembayaran terbaru.';
  }
}
