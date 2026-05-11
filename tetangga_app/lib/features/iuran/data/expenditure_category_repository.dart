import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tetangga_app/core/security/input_sanitizer.dart';
import 'package:tetangga_app/features/iuran/data/models/expenditure_category_model.dart';

/// Repository for expenditure category CRUD operations via Supabase.
class ExpenditureCategoryRepository {
  final SupabaseClient _client;

  ExpenditureCategoryRepository(this._client);

  /// Fetch all active expenditure categories.
  Future<List<ExpenditureCategoryModel>> getCategories() async {
    final response = await _client
        .from('iuran_expenditure_categories')
        .select()
        .eq('is_active', true)
        .order('name', ascending: true);

    return (response as List<dynamic>)
        .map((json) =>
            ExpenditureCategoryModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Create a new expenditure category.
  Future<ExpenditureCategoryModel> createCategory({
    required String name,
    required String description,
  }) async {
    final sanitizedName = InputSanitizer.sanitize(name);
    final sanitizedDescription = InputSanitizer.sanitize(description);

    final response = await _client
        .from('iuran_expenditure_categories')
        .insert({
          'name': sanitizedName,
          'description': sanitizedDescription,
          'is_active': true,
        })
        .select()
        .single();

    return ExpenditureCategoryModel.fromJson(response);
  }

  /// Update an existing expenditure category.
  Future<ExpenditureCategoryModel> updateCategory({
    required String id,
    required String name,
    required String description,
  }) async {
    final sanitizedName = InputSanitizer.sanitize(name);
    final sanitizedDescription = InputSanitizer.sanitize(description);

    final response = await _client
        .from('iuran_expenditure_categories')
        .update({
          'name': sanitizedName,
          'description': sanitizedDescription,
        })
        .eq('id', id)
        .select()
        .single();

    return ExpenditureCategoryModel.fromJson(response);
  }

  /// Soft-delete an expenditure category by marking it inactive.
  Future<void> deactivateCategory(String id) async {
    await _client
        .from('iuran_expenditure_categories')
        .update({'is_active': false})
        .eq('id', id);
  }
}
