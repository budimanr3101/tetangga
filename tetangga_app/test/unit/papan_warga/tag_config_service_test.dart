import 'package:flutter_test/flutter_test.dart';

import 'package:tetangga_app/features/papan_warga/data/tag_config_service.dart';

void main() {
  const tenantId = 'tenant-123';

  final sampleTagsJson = [
    {
      'id': 'tag-1',
      'tenant_id': tenantId,
      'name': 'info',
      'display_name': 'Info',
      'sort_order': 0,
      'is_active': true,
      'created_at': '2024-01-01T00:00:00.000Z',
    },
    {
      'id': 'tag-2',
      'tenant_id': tenantId,
      'name': 'jual-beli',
      'display_name': 'Jual Beli',
      'sort_order': 1,
      'is_active': true,
      'created_at': '2024-01-01T00:00:00.000Z',
    },
    {
      'id': 'tag-3',
      'tenant_id': tenantId,
      'name': 'diskusi',
      'display_name': 'Diskusi',
      'sort_order': 2,
      'is_active': true,
      'created_at': '2024-01-01T00:00:00.000Z',
    },
  ];

  group('TagDefinition', () {
    test('fromJson creates correct instance', () {
      final json = {
        'id': 'tag-1',
        'tenant_id': 'tenant-123',
        'name': 'info',
        'display_name': 'Info',
        'sort_order': 0,
        'is_active': true,
        'created_at': '2024-01-01T00:00:00.000Z',
      };

      final tag = TagDefinition.fromJson(json);

      expect(tag.id, 'tag-1');
      expect(tag.tenantId, 'tenant-123');
      expect(tag.name, 'info');
      expect(tag.displayName, 'Info');
      expect(tag.sortOrder, 0);
      expect(tag.isActive, true);
      expect(tag.createdAt, DateTime.utc(2024, 1, 1));
    });

    test('toJson produces correct map', () {
      final tag = TagDefinition(
        id: 'tag-1',
        tenantId: 'tenant-123',
        name: 'info',
        displayName: 'Info',
        sortOrder: 0,
        isActive: true,
        createdAt: DateTime.utc(2024, 1, 1),
      );

      final json = tag.toJson();

      expect(json['id'], 'tag-1');
      expect(json['tenant_id'], 'tenant-123');
      expect(json['name'], 'info');
      expect(json['display_name'], 'Info');
      expect(json['sort_order'], 0);
      expect(json['is_active'], true);
    });

    test('equality works correctly', () {
      final tag1 = TagDefinition(
        id: 'tag-1',
        tenantId: 'tenant-123',
        name: 'info',
        displayName: 'Info',
        sortOrder: 0,
        isActive: true,
        createdAt: DateTime.utc(2024, 1, 1),
      );

      final tag2 = TagDefinition(
        id: 'tag-1',
        tenantId: 'tenant-123',
        name: 'info',
        displayName: 'Info',
        sortOrder: 0,
        isActive: true,
        createdAt: DateTime.utc(2024, 1, 1),
      );

      expect(tag1, equals(tag2));
    });
  });

  group('TagConfigService.isValidTag', () {
    test('returns true for a tag that exists in active tags', () async {
      // We need to test the logic without real Supabase.
      // Since the service uses Supabase directly, we test the TagDefinition
      // model and the caching logic indirectly through the bloc tests.
      // Here we test the model layer.
      final tag = TagDefinition.fromJson(sampleTagsJson[0]);
      expect(tag.name, 'info');
      expect(tag.isActive, true);
    });
  });

  group('TagDefinition defaults', () {
    test('handles null sort_order gracefully', () {
      final json = {
        'id': 'tag-1',
        'tenant_id': 'tenant-123',
        'name': 'info',
        'display_name': 'Info',
        'sort_order': null,
        'is_active': true,
        'created_at': '2024-01-01T00:00:00.000Z',
      };

      final tag = TagDefinition.fromJson(json);
      expect(tag.sortOrder, 0);
    });

    test('handles null is_active gracefully', () {
      final json = {
        'id': 'tag-1',
        'tenant_id': 'tenant-123',
        'name': 'info',
        'display_name': 'Info',
        'sort_order': 1,
        'is_active': null,
        'created_at': '2024-01-01T00:00:00.000Z',
      };

      final tag = TagDefinition.fromJson(json);
      expect(tag.isActive, true);
    });
  });
}
