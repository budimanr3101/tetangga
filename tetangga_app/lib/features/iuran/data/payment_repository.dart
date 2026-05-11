import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tetangga_app/features/iuran/data/models/payment_model.dart';

/// Repository for payment CRUD operations via Supabase.
class PaymentRepository {
  final SupabaseClient _client;

  PaymentRepository(this._client);

  /// Fetch payments for a specific resident.
  Future<List<PaymentModel>> getMyPayments(String residentId) async {
    final response = await _client
        .from('iuran_payments')
        .select()
        .eq('resident_id', residentId)
        .order('payment_date', ascending: false);

    return (response as List<dynamic>)
        .map((json) => PaymentModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Fetch all payments for the tenant (admin view).
  Future<List<PaymentModel>> getAllPayments({
    String? categoryId,
    DateTime? periodStart,
    DateTime? periodEnd,
  }) async {
    var query = _client
        .from('iuran_payments')
        .select()
        .order('payment_date', ascending: false);

    if (categoryId != null) {
      query = _client
          .from('iuran_payments')
          .select()
          .eq('category_id', categoryId)
          .order('payment_date', ascending: false);
    }

    final response = await query;
    var payments = (response as List<dynamic>)
        .map((json) => PaymentModel.fromJson(json as Map<String, dynamic>))
        .toList();

    // Client-side period filtering if specified
    if (periodStart != null) {
      payments = payments
          .where((p) => !p.periodStart.isBefore(periodStart))
          .toList();
    }
    if (periodEnd != null) {
      payments = payments
          .where((p) => !p.periodEnd.isAfter(periodEnd))
          .toList();
    }

    return payments;
  }

  /// Record a single payment.
  Future<PaymentModel> recordPayment({
    required String residentId,
    required String residentName,
    required String residentUnit,
    required String categoryId,
    required String categoryName,
    required int amount,
    required DateTime periodStart,
    required DateTime periodEnd,
    required DateTime paymentDate,
    String? proofImageUrl,
    required String recordedBy,
  }) async {
    final response = await _client
        .from('iuran_payments')
        .insert({
          'resident_id': residentId,
          'resident_name': residentName,
          'resident_unit': residentUnit,
          'category_id': categoryId,
          'category_name': categoryName,
          'amount': amount,
          'period_start': periodStart.toIso8601String(),
          'period_end': periodEnd.toIso8601String(),
          'payment_date': paymentDate.toIso8601String(),
          'proof_image_url': proofImageUrl,
          'recorded_by': recordedBy,
        })
        .select()
        .single();

    return PaymentModel.fromJson(response);
  }

  /// Record payments for multiple residents at once.
  Future<List<PaymentModel>> recordBulkPayments(
    List<Map<String, dynamic>> payments,
  ) async {
    final response = await _client
        .from('iuran_payments')
        .insert(payments)
        .select();

    return (response as List<dynamic>)
        .map((json) => PaymentModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Check if a payment already exists for the given combination.
  ///
  /// Uniqueness constraint: (tenant_id, resident_id, category_id, period_start).
  Future<bool> isDuplicate({
    required String residentId,
    required String categoryId,
    required DateTime periodStart,
  }) async {
    final response = await _client
        .from('iuran_payments')
        .select('id')
        .eq('resident_id', residentId)
        .eq('category_id', categoryId)
        .eq('period_start', periodStart.toIso8601String());

    return (response as List<dynamic>).isNotEmpty;
  }
}
