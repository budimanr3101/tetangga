import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/papan_warga/data/tag_config_service.dart';

// --- Events ---

abstract class TagConfigEvent extends Equatable {
  const TagConfigEvent();

  @override
  List<Object?> get props => [];
}

/// Triggers loading of active tags from TagConfigService.
class LoadTagsEvent extends TagConfigEvent {
  const LoadTagsEvent();
}

// --- States ---

abstract class TagConfigState extends Equatable {
  const TagConfigState();

  @override
  List<Object?> get props => [];
}

class TagsInitial extends TagConfigState {
  const TagsInitial();
}

class TagsLoading extends TagConfigState {
  const TagsLoading();
}

class TagsLoaded extends TagConfigState {
  final List<TagDefinition> tags;

  const TagsLoaded(this.tags);

  /// Convenience getter for tag names (used by PostValidator).
  List<String> get tagNames => tags.map((t) => t.name).toList();

  @override
  List<Object?> get props => [tags];
}

class TagsError extends TagConfigState {
  final String message;

  const TagsError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

/// Manages the loading and state of configurable tags for Papan Warga.
///
/// Loads active tags from [TagConfigService] on [LoadTagsEvent].
/// The loaded tags are used by the post creation UI for tag selection
/// and by [CreatePostBloc] for validation.
class TagConfigBloc extends Bloc<TagConfigEvent, TagConfigState> {
  final TagConfigService _tagConfigService;

  TagConfigBloc({
    required TagConfigService tagConfigService,
  })  : _tagConfigService = tagConfigService,
        super(const TagsInitial()) {
    on<LoadTagsEvent>(_onLoadTags);
  }

  Future<void> _onLoadTags(
    LoadTagsEvent event,
    Emitter<TagConfigState> emit,
  ) async {
    emit(const TagsLoading());

    try {
      final tags = await _tagConfigService.getActiveTags();
      emit(TagsLoaded(tags));
    } catch (e) {
      emit(TagsError('Gagal memuat tag: ${e.toString()}'));
    }
  }
}
