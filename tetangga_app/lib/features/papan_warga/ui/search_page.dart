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
class SearchPage extends StatefulWidget {
  final List<String> availableTags;

   SearchPage({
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
          backgroundColor: Theme.of(context).colorScheme.surface,
          body: SafeArea(
            child: Column(
              children: [
                _buildSearchHeader(context),
                if (widget.availableTags.isNotEmpty) _buildTagFilters(context),
                 Divider(height: 1, indent: 16, endIndent: 16, color: Colors.transparent),
                Expanded(child: _buildResults(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchHeader(BuildContext context) {
    return Padding(
      padding:  EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.08),
                ),
              ),
              child:  Icon(
                Icons.arrow_back,
                size: 20,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
           SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.08),
                ),
              ),
              child: TextField(
                controller: _searchController,
                focusNode: _focusNode,
                style:  TextStyle(
                  fontSize: 15,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari postingan...',
                  hintStyle: TextStyle(
                    fontSize: 15,
                    color: Theme.of(context).hintColor.withValues(alpha: 0.7),
                  ),
                  prefixIcon:  Icon(
                    Icons.search,
                    size: 20,
                    color: Theme.of(context).hintColor,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            context.read<SearchBloc>().add( ClearFiltersEvent());
                            setState(() {});
                          },
                          icon:  Icon(
                            Icons.close,
                            size: 18,
                            color: Theme.of(context).hintColor,
                          ),
                          splashRadius: 16,
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding:  EdgeInsets.symmetric(vertical: 12),
                ),
                onChanged: (value) {
                  context.read<SearchBloc>().add(SearchQueryChanged(value.trim()));
                  setState(() {});
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTagFilters(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding:  EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: widget.availableTags.length + 1,
        separatorBuilder: (_, _) =>  SizedBox(width: 8),
        itemBuilder: (_, index) {
          if (index == 0) {
            final isSelected = _selectedTag == null;
            return _SearchTagChip(
              label: 'Semua',
              isSelected: isSelected,
              onTap: () {
                setState(() => _selectedTag = null);
                context.read<SearchBloc>().add( TagFilterChanged(null));
              },
            );
          }
          final tag = widget.availableTags[index - 1];
          final isSelected = _selectedTag == tag;
          return _SearchTagChip(
            label: tag,
            isSelected: isSelected,
            onTap: () {
              setState(() => _selectedTag = tag);
              context.read<SearchBloc>().add(TagFilterChanged(tag));
            },
          );
        },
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
          return  Center(
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
            ),
          );
        }
        if (state is SearchEmpty) {
          return _buildEmptyState();
        }
        if (state is SearchResults) {
          return _buildResultsList(state.posts);
        }
        return  SizedBox.shrink();
      },
    );
  }

  Widget _buildInitialState() {
    return Center(
      child: Container(
        margin:  EdgeInsets.symmetric(horizontal: 32),
        padding:  EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.08),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search,
              size: 56,
              color: Theme.of(context).hintColor.withValues(alpha: 0.4),
            ),
             SizedBox(height: 16),
             Text(
              'Cari postingan warga',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
             SizedBox(height: 6),
            Text(
              'Ketik kata kunci atau pilih tag di atas',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Container(
        margin:  EdgeInsets.symmetric(horizontal: 32),
        padding:  EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.08),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 56,
              color: Theme.of(context).hintColor.withValues(alpha: 0.4),
            ),
             SizedBox(height: 16),
             Text(
              'Tidak ditemukan',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
             SizedBox(height: 6),
            Text(
              'Coba kata kunci lain atau ubah filter',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsList(List<PostModel> posts) {
    return ListView.builder(
      padding:  EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      itemCount: posts.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding:  EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Text(
              '${posts.length} hasil ditemukan',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).hintColor.withValues(alpha: 0.8),
              ),
            ),
          );
        }
        final post = posts[index - 1];
        return Padding(
          padding:  EdgeInsets.only(bottom: 14),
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

class _SearchTagChip extends StatefulWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

   _SearchTagChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_SearchTagChip> createState() => _SearchTagChipState();
}

class _SearchTagChipState extends State<_SearchTagChip>
    with SingleTickerProviderStateMixin {
  late AnimationController _pressController;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration:  Duration(milliseconds: 100),
      lowerBound: 0.94,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => _pressController.animateTo(
        0.94,
        duration:  Duration(milliseconds: 80),
      ),
      onTapUp: (_) => _pressController.animateTo(
        1.0,
        duration:  Duration(milliseconds: 120),
        curve: Curves.easeOut,
      ),
      onTapCancel: () => _pressController.animateTo(
        1.0,
        duration:  Duration(milliseconds: 120),
        curve: Curves.easeOut,
      ),
      child: AnimatedBuilder(
        animation: _pressController,
        builder: (context, child) => Transform.scale(
          scale: _pressController.value,
          child: child,
        ),
        child: AnimatedContainer(
          duration:  Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding:  EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: widget.isSelected
                ? AppColors.primary.withValues(alpha: 0.12)
                : Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: widget.isSelected
                  ? AppColors.primary.withValues(alpha: 0.35)
                  : Theme.of(context).dividerColor.withValues(alpha: 0.08),
            ),
            boxShadow: widget.isSelected
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      blurRadius: 8,
                      spreadRadius: -2,
                    ),
                  ]
                : null,
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: widget.isSelected ? FontWeight.w700 : FontWeight.w500,
              color: widget.isSelected
                  ? AppColors.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
