import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/papan_warga/data/models/post_model.dart';
import 'package:tetangga_app/features/papan_warga/data/post_repository.dart';

// --- Events ---

abstract class SearchEvent extends Equatable {
  const SearchEvent();

  @override
  List<Object?> get props => [];
}

class SearchQueryChanged extends SearchEvent {
  final String query;

  const SearchQueryChanged(this.query);

  @override
  List<Object?> get props => [query];
}

class TagFilterChanged extends SearchEvent {
  final String? tag;

  const TagFilterChanged(this.tag);

  @override
  List<Object?> get props => [tag];
}

class ClearFiltersEvent extends SearchEvent {
  const ClearFiltersEvent();
}

// --- States ---

abstract class SearchState extends Equatable {
  const SearchState();

  @override
  List<Object?> get props => [];
}

class SearchInitial extends SearchState {
  const SearchInitial();
}

class SearchLoading extends SearchState {
  const SearchLoading();
}

class SearchResults extends SearchState {
  final List<PostModel> posts;
  final String query;
  final String? tag;

  const SearchResults({
    required this.posts,
    required this.query,
    this.tag,
  });

  @override
  List<Object?> get props => [posts, query, tag];
}

class SearchEmpty extends SearchState {
  const SearchEmpty();
}

// --- BLoC ---

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  final PostRepository _postRepository;
  Timer? _debounceTimer;
  String _currentQuery = '';
  String? _currentTag;

  SearchBloc({required PostRepository postRepository})
      : _postRepository = postRepository,
        super(const SearchInitial()) {
    on<SearchQueryChanged>(_onQueryChanged);
    on<TagFilterChanged>(_onTagFilterChanged);
    on<ClearFiltersEvent>(_onClearFilters);
  }

  Future<void> _onQueryChanged(
    SearchQueryChanged event,
    Emitter<SearchState> emit,
  ) async {
    _currentQuery = event.query;

    // Cancel previous debounce timer
    _debounceTimer?.cancel();

    if (_currentQuery.isEmpty && _currentTag == null) {
      emit(const SearchInitial());
      return;
    }

    // Debounce 300ms
    final completer = Completer<void>();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      completer.complete();
    });

    await completer.future;

    // Check if query is still the same after debounce
    if (_currentQuery != event.query) return;

    await _performSearch(emit);
  }

  Future<void> _onTagFilterChanged(
    TagFilterChanged event,
    Emitter<SearchState> emit,
  ) async {
    _currentTag = event.tag;
    await _performSearch(emit);
  }

  Future<void> _onClearFilters(
    ClearFiltersEvent event,
    Emitter<SearchState> emit,
  ) async {
    _currentQuery = '';
    _currentTag = null;
    _debounceTimer?.cancel();
    emit(const SearchInitial());
  }

  Future<void> _performSearch(Emitter<SearchState> emit) async {
    if (_currentQuery.isEmpty && _currentTag == null) {
      emit(const SearchInitial());
      return;
    }

    emit(const SearchLoading());

    try {
      final posts = await _postRepository.searchPosts(
        _currentQuery,
        tag: _currentTag,
      );

      if (posts.isEmpty) {
        emit(const SearchEmpty());
      } else {
        emit(SearchResults(
          posts: posts,
          query: _currentQuery,
          tag: _currentTag,
        ));
      }
    } catch (e) {
      emit(const SearchEmpty());
    }
  }

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    return super.close();
  }
}
