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

  /// Create a new payment transaction for a single bill.
  ///
  /// For multi-bill payments use [createCombinedPayment]. This wrapper exists
  /// for backward compatibility — it delegates to the combined endpoint with
  /// a 1-item list.
  Future<PaymentTransaction> createPayment({
    required String categoryId,
    required String periodStart,
    required String periodEnd,
    required int amount,
  }) {
    return createCombinedPayment(items: [
      BillItem(
        categoryId: categoryId,
        periodStart: periodStart,
        periodEnd: periodEnd,
        amount: amount,
      ),
    ]);
  }

  /// Create a single Midtrans transaction that bundles one or more bills.
  ///
  /// Total amount = sum of all `items[i].amount`. The Midtrans page shows
  /// each bill as a line item. Settlement creates one `iuran_payments` row
  /// per item via the webhook.
  ///
  /// Returns a [PaymentTransaction] with the snap token and redirect URL.
  /// Throws [PaymentException] on failure.
  Future<PaymentTransaction> createCombinedPayment({
    required List<BillItem> items,
  }) async {
    if (items.isEmpty) {
      throw const PaymentException('Tidak ada tagihan yang dipilih');
    }

    final response = await _client.functions.invoke(
      'create-payment',
      body: {
        'items': items.map((it) => it.toMap()).toList(),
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
      itemCount: (data['item_count'] as int?) ?? items.length,
      totalAmount: (data['total_amount'] as int?) ??
          items.fold<int>(0, (sum, it) => sum + it.amount),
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
  final int itemCount;
  final int totalAmount;

  const PaymentTransaction({
    required this.snapToken,
    required this.redirectUrl,
    required this.orderId,
    this.itemCount = 1,
    this.totalAmount = 0,
  });
}

/// One bill bundled into a combined payment transaction.
class BillItem {
  final String categoryId;
  final String periodStart;
  final String periodEnd;
  final int amount;

  const BillItem({
    required this.categoryId,
    required this.periodStart,
    required this.periodEnd,
    required this.amount,
  });

  Map<String, dynamic> toMap() => {
        'category_id': categoryId,
        'period_start': periodStart,
        'period_end': periodEnd,
        'amount': amount,
      };
}

/// Exception thrown when a payment operation fails.
class PaymentException implements Exception {
  final String message;
  const PaymentException(this.message);

  @override
  String toString() => message;
}
