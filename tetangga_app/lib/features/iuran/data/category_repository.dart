import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tetangga_app/core/security/input_sanitizer.dart';
import 'package:tetangga_app/features/iuran/data/models/category_model.dart';

/// Repository for Iuran category CRUD operations via Supabase.
class CategoryRepository {
  final SupabaseClient _client;

  CategoryRepository(this._client);

  /// Fetch all active categories for the current tenant.
  Future<List<IuranCategoryModel>> getCategories() async {
    final response = await _client
        .from('iuran_categories')
        .select()
        .eq('is_active', true)
        .order('name', ascending: true);

    return (response as List<dynamic>)
        .map((json) => IuranCategoryModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Create a new dues category.
  ///
  /// Sanitizes [name] and [description] fields before insertion.
  Future<IuranCategoryModel> createCategory({
    required String name,
    required String description,
    required int amount,
    required IuranFrequency frequency,
    Map<String, int> unitTypeAmounts = const {},
  }) async {
    final sanitizedName = InputSanitizer.sanitize(name);
    final sanitizedDescription = InputSanitizer.sanitize(description);

    final response = await _client
        .from('iuran_categories')
        .insert({
          'name': sanitizedName,
          'description': sanitizedDescription,
          'amount': amount,
          'frequency': frequency.toJsonString(),
          'unit_type_amounts': unitTypeAmounts,
          'is_active': true,
        })
        .select()
        .single();

    return IuranCategoryModel.fromJson(response);
  }

  /// Update an existing category.
  ///
  /// Changes apply to future periods only (historical immutability).
  Future<IuranCategoryModel> updateCategory({
    required String id,
    required String name,
    required String description,
    required int amount,
    required IuranFrequency frequency,
    Map<String, int> unitTypeAmounts = const {},
  }) async {
    final sanitizedName = InputSanitizer.sanitize(name);
    final sanitizedDescription = InputSanitizer.sanitize(description);

    final response = await _client
        .from('iuran_categories')
        .update({
          'name': sanitizedName,
          'description': sanitizedDescription,
          'amount': amount,
          'frequency': frequency.toJsonString(),
          'unit_type_amounts': unitTypeAmounts,
        })
        .eq('id', id)
        .select()
        .single();

    return IuranCategoryModel.fromJson(response);
  }

  /// Soft-delete a category by marking it inactive.
  Future<void> deactivateCategory(String id) async {
    await _client
        .from('iuran_categories')
        .update({'is_active': false})
        .eq('id', id);
  }
}
