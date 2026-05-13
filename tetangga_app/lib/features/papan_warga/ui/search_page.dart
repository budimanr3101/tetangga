import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/features/papan_warga/bloc/search_bloc.dart';
import 'package:tetangga_app/features/papan_warga/data/models/post_model.dart';
import 'package:tetangga_app/features/papan_warga/data/post_repository.dart';
import 'package:tetangga_app/features/papan_warga/ui/post_detail_page.dart';
import 'package:tetangga_app/features/papan_warga/ui/widgets/post_card.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Full-screen search page for Papan Warga posts.
///
/// Features:
/// - Auto-focus text field with debounced search (300ms)
/// - Tag filter chips below search bar
/// - Results displayed as post cards
/// - Empty state and loading indicators
class SearchPage extends StatefulWidget {
  final List<String> availableTags;

  const SearchPage({
    super.key,
    this.availableTags = const [],
  });

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  String? _selectedTag;

  @override
  void initState() {
    super.initState();
    // Auto-focus the search field on open
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SearchBloc(
        postRepository: PostRepository(Supabase.instance.client),
      ),
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Column(
              children: [
                // Search header
                _buildSearchHeader(context),
                // Tag filters
                if (widget.availableTags.isNotEmpty) _buildTagFilters(context),
                // Results
                Expanded(child: _buildResults(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 12, 16, 8),
      color: AppColors.surface,
      child: Row(
        children: [
          // Back button
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back, size: 22, color: AppColors.textPrimary),
            splashRadius: 20,
          ),
          // Search field
          Expanded(
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                controller: _searchController,
                focusNode: _focusNode,
                style: const TextStyle(fontSize: 15, color: AppColors.textPrimary),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari postingan...',
                  hintStyle: const TextStyle(fontSize: 15, color: AppColors.textTertiary),
                  prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.textTertiary),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            context.read<SearchBloc>().add(const ClearFiltersEvent());
                            setState(() {});
                          },
                          icon: const Icon(Icons.close, size: 18, color: AppColors.textTertiary),
                          splashRadius: 16,
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onChanged: (value) {
                  context.read<SearchBloc>().add(SearchQueryChanged(value.trim()));
                  setState(() {}); // Update clear button visibility
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTagFilters(BuildContext context) {
    return Container(
      color: AppColors.surface,
      child: SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          itemCount: widget.availableTags.length + 1,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, index) {
            if (index == 0) {
              final isSelected = _selectedTag == null;
              return _buildChip(
                context,
                label: 'Semua',
                isSelected: isSelected,
                onTap: () {
                  setState(() => _selectedTag = null);
                  context.read<SearchBloc>().add(const TagFilterChanged(null));
                },
              );
            }
            final tag = widget.availableTags[index - 1];
            final isSelected = _selectedTag == tag;
            return _buildChip(
              context,
              label: tag,
              isSelected: isSelected,
              onTap: () {
                setState(() => _selectedTag = tag);
                context.read<SearchBloc>().add(TagFilterChanged(tag));
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildChip(BuildContext context, {
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary.withValues(alpha: 0.1) : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: isSelected ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildResults(BuildContext context) {
    return BlocBuilder<SearchBloc, SearchState>(
      builder: (context, state) {
        if (state is SearchInitial) {
          return _buildInitialState();
        }

        if (state is SearchLoading) {
          return const Center(
            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
          );
        }

        if (state is SearchEmpty) {
          return _buildEmptyState();
        }

        if (state is SearchResults) {
          return _buildResultsList(state.posts);
        }

        return const SizedBox.shrink();
      },
    );
  }

  Widget _buildInitialState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search,
            size: 48,
            color: AppColors.textTertiary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          const Text(
            'Cari postingan warga',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 4),
          const Text(
            'Ketik kata kunci atau pilih tag',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_off,
            size: 48,
            color: AppColors.textTertiary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          const Text(
            'Tidak ditemukan',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 4),
          const Text(
            'Coba kata kunci lain atau ubah filter',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsList(List<PostModel> posts) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: posts.length,
      itemBuilder: (context, index) {
        final post = posts[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PostCard(
            post: post,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PostDetailPage(
                    post: post,
                    isLiked: post.isLiked,
                    likeCount: post.likeCount,
                  ),
                ),
              );
            },
            onCommentTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PostDetailPage(
                    post: post,
                    isLiked: post.isLiked,
                    likeCount: post.likeCount,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
