import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:tetangga_app/features/papan_warga/bloc/tag_config_bloc.dart';
import 'package:tetangga_app/features/papan_warga/data/tag_config_service.dart';

// --- Mocks ---

class MockTagConfigService extends Mock implements TagConfigService {}

void main() {
  late MockTagConfigService mockTagConfigService;

  final sampleTags = [
    TagDefinition(
      id: 'tag-1',
      tenantId: 'tenant-123',
      name: 'info',
      displayName: 'Info',
      sortOrder: 0,
      isActive: true,
      createdAt: DateTime.utc(2024, 1, 1),
    ),
    TagDefinition(
      id: 'tag-2',
      tenantId: 'tenant-123',
      name: 'jual-beli',
      displayName: 'Jual Beli',
      sortOrder: 1,
      isActive: true,
      createdAt: DateTime.utc(2024, 1, 1),
    ),
    TagDefinition(
      id: 'tag-3',
      tenantId: 'tenant-123',
      name: 'diskusi',
      displayName: 'Diskusi',
      sortOrder: 2,
      isActive: true,
      createdAt: DateTime.utc(2024, 1, 1),
    ),
  ];

  setUp(() {
    mockTagConfigService = MockTagConfigService();
  });

  group('TagConfigBloc', () {
    blocTest<TagConfigBloc, TagConfigState>(
      'emits [TagsLoading, TagsLoaded] when LoadTagsEvent succeeds',
      build: () {
        when(() => mockTagConfigService.getActiveTags())
            .thenAnswer((_) async => sampleTags);
        return TagConfigBloc(tagConfigService: mockTagConfigService);
      },
      act: (bloc) => bloc.add(const LoadTagsEvent()),
      expect: () => [
        const TagsLoading(),
        TagsLoaded(sampleTags),
      ],
      verify: (_) {
        verify(() => mockTagConfigService.getActiveTags()).called(1);
      },
    );

    blocTest<TagConfigBloc, TagConfigState>(
      'emits [TagsLoading, TagsError] when LoadTagsEvent fails',
      build: () {
        when(() => mockTagConfigService.getActiveTags())
            .thenThrow(Exception('Network error'));
        return TagConfigBloc(tagConfigService: mockTagConfigService);
      },
      act: (bloc) => bloc.add(const LoadTagsEvent()),
      expect: () => [
        const TagsLoading(),
        isA<TagsError>(),
      ],
    );

    blocTest<TagConfigBloc, TagConfigState>(
      'emits [TagsLoading, TagsLoaded] with empty list when no tags exist',
      build: () {
        when(() => mockTagConfigService.getActiveTags())
            .thenAnswer((_) async => []);
        return TagConfigBloc(tagConfigService: mockTagConfigService);
      },
      act: (bloc) => bloc.add(const LoadTagsEvent()),
      expect: () => [
        const TagsLoading(),
        const TagsLoaded([]),
      ],
    );

    test('initial state is TagsInitial', () {
      when(() => mockTagConfigService.getActiveTags())
          .thenAnswer((_) async => []);
      final bloc = TagConfigBloc(tagConfigService: mockTagConfigService);
      expect(bloc.state, const TagsInitial());
    });
  });

  group('TagsLoaded', () {
    test('tagNames returns list of tag name strings', () {
      final state = TagsLoaded(sampleTags);
      expect(state.tagNames, ['info', 'jual-beli', 'diskusi']);
    });

    test('tagNames returns empty list when no tags', () {
      const state = TagsLoaded([]);
      expect(state.tagNames, isEmpty);
    });
  });
}
