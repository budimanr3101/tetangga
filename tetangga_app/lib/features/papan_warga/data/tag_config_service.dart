import 'package:equatable/equatable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A tag definition for Papan Warga posts.
///
/// Tags are configurable per tenant and stored in the
/// `papan_warga_tags` table.
class TagDefinition extends Equatable {
  final String id;
  final String tenantId;
  final String name;
  final String displayName;
  final int sortOrder;
  final bool isActive;
  final DateTime createdAt;

  const TagDefinition({
    required this.id,
    required this.tenantId,
    required this.name,
    required this.displayName,
    required this.sortOrder,
    required this.isActive,
    required this.createdAt,
  });

  factory TagDefinition.fromJson(Map<String, dynamic> json) {
    return TagDefinition(
      id: json['id'] as String,
      tenantId: json['tenant_id'] as String,
      name: json['name'] as String,
      displayName: json['display_name'] as String,
      sortOrder: json['sort_order'] as int? ?? 0,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tenant_id': tenantId,
      'name': name,
      'display_name': displayName,
      'sort_order': sortOrder,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [
        id,
        tenantId,
        name,
        displayName,
        sortOrder,
        isActive,
        createdAt,
      ];
}

/// Service for managing per-tenant tag configuration for Papan Warga.
///
/// Queries the `papan_warga_tags` table and caches active tags in memory.
/// Cache is invalidated on any mutation (add, deactivate, reorder).
class TagConfigService {
  final SupabaseClient _client;
  final String _tenantId;

  /// In-memory cache of active tags.
  List<TagDefinition>? _cachedTags;

  TagConfigService({
    required SupabaseClient client,
    required String tenantId,
  })  : _client = client,
        _tenantId = tenantId;

  /// Get all active tags for the current tenant, ordered by sort_order.
  ///
  /// Returns cached tags if available; otherwise fetches from the database.
  Future<List<TagDefinition>> getActiveTags() async {
    if (_cachedTags != null) {
      return _cachedTags!;
    }

    final response = await _client
        .from('papan_warga_tags')
        .select()
        .eq('tenant_id', _tenantId)
        .eq('is_active', true)
        .order('sort_order', ascending: true);

    _cachedTags = (response as List<dynamic>)
        .map((json) => TagDefinition.fromJson(json as Map<String, dynamic>))
        .toList();

    return _cachedTags!;
  }

  /// Check if a tag name exists in the tenant's active tags.
  Future<bool> isValidTag(String tagName) async {
    final tags = await getActiveTags();
    return tags.any((tag) => tag.name == tagName);
  }

  /// Add a new tag to the tenant's configuration (admin only).
  ///
  /// The new tag is appended at the end of the sort order.
  Future<TagDefinition> addTag({
    required String name,
    required String displayName,
  }) async {
    // Determine next sort order
    final tags = await getActiveTags();
    final nextOrder = tags.isEmpty ? 0 : tags.last.sortOrder + 1;

    final response = await _client
        .from('papan_warga_tags')
        .insert({
          'tenant_id': _tenantId,
          'name': name,
          'display_name': displayName,
          'sort_order': nextOrder,
          'is_active': true,
        })
        .select()
        .single();

    final newTag = TagDefinition.fromJson(response);

    // Invalidate cache
    _invalidateCache();

    return newTag;
  }

  /// Deactivate a tag by ID (preserves existing posts with that tag).
  Future<void> deactivateTag(String tagId) async {
    await _client
        .from('papan_warga_tags')
        .update({'is_active': false})
        .eq('id', tagId)
        .eq('tenant_id', _tenantId);

    // Invalidate cache
    _invalidateCache();
  }

  /// Reorder tags by updating sort_order for each tag ID in the list.
  ///
  /// [tagIdsInOrder] should contain the tag IDs in the desired display order.
  Future<void> reorderTags(List<String> tagIdsInOrder) async {
    for (var i = 0; i < tagIdsInOrder.length; i++) {
      await _client
          .from('papan_warga_tags')
          .update({'sort_order': i})
          .eq('id', tagIdsInOrder[i])
          .eq('tenant_id', _tenantId);
    }

    // Invalidate cache
    _invalidateCache();
  }

  /// Invalidate the in-memory cache, forcing a fresh fetch on next access.
  void _invalidateCache() {
    _cachedTags = null;
  }
}
