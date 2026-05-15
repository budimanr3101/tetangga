import 'package:supabase_flutter/supabase_flutter.dart';

/// Service for creating online payment transactions via Midtrans.
///
/// Flow:
/// 1. App calls [createPayment] → Edge Function creates Midtrans Snap transaction
/// 2. App receives snap_token/redirect_url → opens payment page in WebView
/// 3. User pays via VA/QRIS/e-wallet
/// 4. Midtrans sends webhook → Edge Function marks payment as settled
/// 5. App polls or listens for status change
class PaymentGatewayService {
  final SupabaseClient _client;

  PaymentGatewayService(this._client);

  /// Create a new payment transaction.
  ///
  /// Returns a map with:
  /// - `snap_token`: Midtrans Snap token for payment page
  /// - `redirect_url`: URL to open in WebView for payment
  /// - `order_id`: Our internal order ID for tracking
  ///
  /// Throws on failure.
  Future<PaymentTransaction> createPayment({
    required String categoryId,
    required String periodStart,
    required String periodEnd,
    required int amount,
  }) async {
    final response = await _client.functions.invoke(
      'create-payment',
      body: {
        'category_id': categoryId,
        'period_start': periodStart,
        'period_end': periodEnd,
        'amount': amount,
      },
    );

    if (response.status != 200) {
      final error = response.data is Map ? response.data['error'] : 'Unknown error';
      throw PaymentException('Gagal membuat pembayaran: $error');
    }

    final data = response.data as Map<String, dynamic>;
    return PaymentTransaction(
      snapToken: data['snap_token'] as String,
      redirectUrl: data['redirect_url'] as String,
      orderId: data['order_id'] as String,
    );
  }

  /// Check the status of a payment transaction.
  ///
  /// Returns the current status: 'pending', 'settlement', 'expire', 'cancel', 'deny'
  Future<String> checkStatus(String orderId) async {
    final response = await _client
        .from('payment_transactions')
        .select('status')
        .eq('order_id', orderId)
        .single();

    return response['status'] as String;
  }

  /// Get all pending transactions for the current user.
  Future<List<Map<String, dynamic>>> getPendingTransactions() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return [];

    final response = await _client
        .from('payment_transactions')
        .select('*')
        .eq('resident_id', userId)
        .eq('status', 'pending')
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  /// Get transaction history for the current user.
  Future<List<Map<String, dynamic>>> getTransactionHistory({int limit = 20}) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return [];

    final response = await _client
        .from('payment_transactions')
        .select('*, iuran_categories(name)')
        .eq('resident_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);

    return List<Map<String, dynamic>>.from(response);
  }
}

/// Result of creating a payment transaction.
class PaymentTransaction {
  final String snapToken;
  final String redirectUrl;
  final String orderId;

  const PaymentTransaction({
    required this.snapToken,
    required this.redirectUrl,
    required this.orderId,
  });
}

/// Exception thrown when a payment operation fails.
class PaymentException implements Exception {
  final String message;
  const PaymentException(this.message);

  @override
  String toString() => message;
}
