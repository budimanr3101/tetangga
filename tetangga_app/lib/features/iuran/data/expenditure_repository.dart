import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tetangga_app/core/security/input_sanitizer.dart';
import 'package:tetangga_app/features/iuran/data/models/expenditure_model.dart';

/// Repository for expenditure CRUD operations via Supabase.
class ExpenditureRepository {
  final SupabaseClient _client;

  ExpenditureRepository(this._client);

  /// Fetch all expenditures, optionally filtered by category and date range.
  Future<List<ExpenditureModel>> getExpenditures({
    String? categoryId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    var query = _client
        .from('iuran_expenditures')
        .select()
        .order('expenditure_date', ascending: false);

    if (categoryId != null) {
      query = _client
          .from('iuran_expenditures')
          .select()
          .eq('category_id', categoryId)
          .order('expenditure_date', ascending: false);
    }

    final response = await query;
    var expenditures = (response as List<dynamic>)
        .map((json) => ExpenditureModel.fromJson(json as Map<String, dynamic>))
        .toList();

    // Client-side date filtering if specified
    if (startDate != null) {
      expenditures = expenditures
          .where((e) => !e.expenditureDate.isBefore(startDate))
          .toList();
    }
    if (endDate != null) {
      expenditures = expenditures
          .where((e) => !e.expenditureDate.isAfter(endDate))
          .toList();
    }

    return expenditures;
  }

  /// Log a new expenditure.
  Future<ExpenditureModel> logExpenditure({
    required String categoryId,
    required String categoryName,
    required String description,
    required int amount,
    required DateTime expenditureDate,
    String? proofImageUrl,
    required String recordedBy,
  }) async {
    final sanitizedDescription = InputSanitizer.sanitize(description);

    final response = await _client
        .from('iuran_expenditures')
        .insert({
          'category_id': categoryId,
          'category_name': categoryName,
          'description': sanitizedDescription,
          'amount': amount,
          'expenditure_date': expenditureDate.toIso8601String(),
          'proof_image_url': proofImageUrl,
          'recorded_by': recordedBy,
        })
        .select()
        .single();

    return ExpenditureModel.fromJson(response);
  }

  /// Get the total expenditure sum for a given month.
  Future<int> getMonthlySum({
    required int year,
    required int month,
  }) async {
    final startDate = DateTime(year, month);
    final endDate = DateTime(year, month + 1);

    final response = await _client
        .from('iuran_expenditures')
        .select('amount')
        .gte('expenditure_date', startDate.toIso8601String())
        .lt('expenditure_date', endDate.toIso8601String());

    final records = response as List<dynamic>;
    var total = 0;
    for (final record in records) {
      total += ((record as Map<String, dynamic>)['amount'] as num).toInt();
    }
    return total;
  }
}
