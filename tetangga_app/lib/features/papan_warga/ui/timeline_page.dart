import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgresChangeEvent, Supabase;

import 'package:tetangga_app/features/papan_warga/bloc/timeline_bloc.dart';
import 'package:tetangga_app/features/papan_warga/ui/widgets/post_card.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Premium timeline page for Papan Warga (Community Board).
///
/// Displays:
/// - Pinned announcements carousel (glassmorphism cards)
/// - Tag filter chips (premium pill style)
/// - Post list with infinite scroll, premium empty/error states,
///   pull-to-refresh with shimmer loading.
class TimelinePage extends StatefulWidget {
  final List<String> availableTags;
  final VoidCallback? onCreatePost;
  final void Function(String postId)? onPostTap;

   TimelinePage({
    super.key,
    this.availableTags = const [],
    this.onCreatePost,
    this.onPostTap,
  });

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  final _scrollController = ScrollController();
  late final PageController _announcementPageController;
  String? _selectedTag;
  List<Map<String, dynamic>> _pinnedAnnouncements = [];
  DateTime? _lastAnnouncementLoad;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _announcementPageController = PageController(viewportFraction: 0.88);
    _loadPinnedAnnouncements();
    _subscribeToAnnouncements();
  }

  @override
  void didUpdateWidget(covariant TimelinePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = DateTime.now();
    if (_lastAnnouncementLoad == null ||
        now.difference(_lastAnnouncementLoad!).inSeconds >= 30) {
      _loadPinnedAnnouncements();
    }
  }

  void _subscribeToAnnouncements() {
    Supabase.instance.client
        .channel('pinned-announcements')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'pengumuman_announcements',
          callback: (payload) {
            _loadPinnedAnnouncements();
          },
        )
        .subscribe();
  }

  Future<void> _loadPinnedAnnouncements() async {
    try {
      final client = Supabase.instance.client;
      final response = await client
          .from('pengumuman_announcements')
          .select('*, profiles!author_id(display_name)')
          .eq('is_pinned', true)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _pinnedAnnouncements =
              List<Map<String, dynamic>>.from(response);
          _lastAnnouncementLoad = DateTime.now();
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _announcementPageController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      context.read<TimelineBloc>().add( LoadMoreEvent());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<TimelineBloc, TimelineState>(
      listener: (context, state) {
        if (state is TimelineLoaded) {
          _loadPinnedAnnouncements();
        }
      },
      child: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        onRefresh: () async {
          context.read<TimelineBloc>().add( RefreshTimelineEvent());
          await _loadPinnedAnnouncements();
        },
        child: CustomScrollView(
          controller: _scrollController,
          physics:  AlwaysScrollableScrollPhysics(),
          slivers: [
            // Spacer below fixed AppBar
             SliverToBoxAdapter(
              child: SizedBox(height: 12),
            ),
            // Pinned announcements carousel
            if (_pinnedAnnouncements.isNotEmpty)
              SliverToBoxAdapter(
                child: _buildAnnouncementsCarousel(),
              ),
            // Tag filter chips
            if (widget.availableTags.isNotEmpty)
              SliverToBoxAdapter(
                child: _buildTagFilters(),
              ),
            // Post list
            _buildPostSliver(),
          ],
        ),
      ),
    );
  }

  Widget _buildPostSliver() {
    return BlocBuilder<TimelineBloc, TimelineState>(
      builder: (context, state) {
        if (state is TimelineLoading) {
          return SliverToBoxAdapter(child: _buildShimmerLoading());
        }

        if (state is TimelineError) {
          return SliverFillRemaining(
            hasScrollBody: false,
            child: _buildErrorState(state.message),
          );
        }

        if (state is TimelineLoaded) {
          final filteredPosts = _selectedTag == null
              ? state.posts
              : state.posts
                  .where((p) => p.tag == _selectedTag)
                  .toList();

          if (filteredPosts.isEmpty) {
            return SliverFillRemaining(
              hasScrollBody: false,
              child: _buildEmptyState(_selectedTag),
            );
          }

          return SliverPadding(
            padding:  EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  if (index >= filteredPosts.length) {
                    return  Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    );
                  }

                  final post = filteredPosts[index];
                  return Padding(
                    padding:  EdgeInsets.only(bottom: 14),
                    child: PostCard(
                      post: post,
                      onTap: () => widget.onPostTap?.call(post.id),
                      onCommentTap: () => widget.onPostTap?.call(post.id),
                    ),
                  );
                },
                childCount: filteredPosts.length + (state.hasMore ? 1 : 0),
              ),
            ),
          );
        }

        return  SliverToBoxAdapter(child: SizedBox.shrink());
      },
    );
  }

  Widget _buildShimmerLoading() {
    return Padding(
      padding:  EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: List.generate(
          4,
          (_) => Padding(
            padding:  EdgeInsets.only(bottom: 14),
            child: Container(
              height: 180,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Padding(
        padding:  EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child:  Icon(
                Icons.error_outline,
                size: 32,
                color: AppColors.error,
              ),
            ),
             SizedBox(height: 16),
             Text(
              'Gagal memuat postingan',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
             SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style:  TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
             SizedBox(height: 20),
            GestureDetector(
              onTap: () {
                context.read<TimelineBloc>().add( RefreshTimelineEvent());
              },
              child: Container(
                padding:  EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.2),
                  ),
                ),
                child:  Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.refresh,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Coba Lagi',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(String? tag) {
    return Center(
      child: Padding(
        padding:  EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.06),
                ),
              ),
              child:  Icon(
                Icons.article_outlined,
                size: 36,
                color: Theme.of(context).hintColor,
              ),
            ),
             SizedBox(height: 20),
            Text(
              tag == null
                  ? 'Belum ada postingan'
                  : 'Tidak ada postingan "$tag"',
              style:  TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
             SizedBox(height: 6),
            Text(
              'Jadilah yang pertama berbagi!',
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnnouncementsCarousel() {
    return SizedBox(
      height: 148,
      child: PageView.builder(
        controller: _announcementPageController,
        itemCount: _pinnedAnnouncements.length,
        padEnds: false,
        itemBuilder: (context, index) {
          return Padding(
            padding: EdgeInsets.only(
              left: index == 0 ? 16 : 8,
              right: index == _pinnedAnnouncements.length - 1 ? 16 : 8,
            ),
            child: _buildAnnouncementBanner(_pinnedAnnouncements[index]),
          );
        },
      ),
    );
  }

  Widget _buildAnnouncementBanner(Map<String, dynamic> ann) {
    final title = ann['title'] as String? ?? '';
    final body = ann['body'] as String? ?? '';
    final priority = ann['priority'] as String? ?? 'normal';
    final createdAt = _safeParseDate(ann['created_at']);
    final authorProfile = ann['profiles'] as Map<String, dynamic>?;
    final authorName = authorProfile?['display_name'] as String? ?? 'Admin';
    final attachments = ann['attachments'] as List<dynamic>? ?? [];
    final imageUrl = attachments.isNotEmpty
        ? (attachments.first as Map<String, dynamic>)['url'] as String?
        : null;

    final Color priorityColor;
    final String priorityLabel;
    switch (priority) {
      case 'urgent':
        priorityColor = AppColors.error;
        priorityLabel = 'DARURAT';
      case 'important':
        priorityColor = AppColors.warning;
        priorityLabel = 'PENTING';
      default:
        priorityColor = AppColors.primary;
        priorityLabel = 'PENGUMUMAN';
    }

    return GestureDetector(
      onTap: () => _showAnnouncementDetail(context, ann),
      child: Container(
        height: 140,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.08),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 16,
              spreadRadius: -4,
              offset:  Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(width: 4, height: double.infinity, color: priorityColor),
            Expanded(
              child: Padding(
                padding:  EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.push_pin_outlined,
                              size: 12,
                              color: priorityColor.withValues(alpha: 0.8),
                            ),
                             SizedBox(width: 6),
                            Container(
                              padding:  EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: priorityColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: priorityColor.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Text(
                                priorityLabel,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: priorityColor,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                         SizedBox(height: 8),
                        Text(
                          title,
                          style:  TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.onSurface,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                         SizedBox(height: 4),
                        Text(
                          body,
                          style:  TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                    Text(
                      createdAt != null
                          ? '${_formatRelativeTime(createdAt)} · $authorName'
                          : authorName,
                      style:  TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (imageUrl != null && imageUrl.isNotEmpty) ...[
               SizedBox(width: 10),
              Padding(
                padding:  EdgeInsets.only(right: 14, top: 12, bottom: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 72,
                        height: 72,
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        child:  Icon(
                          Icons.broken_image_outlined,
                          size: 24,
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showAnnouncementDetail(BuildContext context, Map<String, dynamic> ann) {
    final title = ann['title'] as String? ?? '';
    final body = ann['body'] as String? ?? '';
    final priority = ann['priority'] as String? ?? 'normal';
    final createdAt = _safeParseDate(ann['created_at']);
    final authorProfile = ann['profiles'] as Map<String, dynamic>?;
    final authorName = authorProfile?['display_name'] as String? ?? 'Admin';
    final attachments = ann['attachments'] as List<dynamic>? ?? [];

    final Color badgeColor = priority == 'urgent'
        ? AppColors.error
        : priority == 'important'
            ? AppColors.warning
            : AppColors.primary;
    final String badgeLabel = priority == 'urgent'
        ? 'DARURAT'
        : priority == 'important'
            ? 'PENTING'
            : 'PENGUMUMAN';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        maxChildSize: 0.92,
        minChildSize: 0.4,
        expand: false,
        builder: (_, scrollController) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius:  BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.08),
              ),
            ),
          ),
          child: SingleChildScrollView(
            controller: scrollController,
            padding:  EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(context).dividerColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                 SizedBox(height: 20),
                Container(
                  padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: badgeColor.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Text(
                    badgeLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: badgeColor,
                    ),
                  ),
                ),
                 SizedBox(height: 14),
                Text(
                  title,
                  style:  TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.onSurface,
                    letterSpacing: -0.3,
                    height: 1.3,
                  ),
                ),
                 SizedBox(height: 10),
                Text(
                  createdAt != null
                      ? '$authorName · ${_formatRelativeTime(createdAt)}'
                      : authorName,
                  style:  TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).hintColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                 SizedBox(height: 20),
                if (attachments.isNotEmpty) ...[
                  ...attachments.map((a) {
                    final attachment = a as Map<String, dynamic>;
                    final url = attachment['url'] as String? ?? '';
                    final type = attachment['type'] as String? ?? '';
                    if (type == 'image' && url.isNotEmpty) {
                      return Padding(
                        padding:  EdgeInsets.only(bottom: 12),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(
                            url,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              height: 120,
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child:  Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: Theme.of(context).hintColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }
                    return  SizedBox.shrink();
                  }),
                ],
                Text(
                  body,
                  style:  TextStyle(
                    fontSize: 15,
                    color: Theme.of(context).colorScheme.onSurface,
                    height: 1.65,
                  ),
                ),
                 SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTagFilters() {
    return Container(
      height: 52,
      padding:  EdgeInsets.symmetric(vertical: 8),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding:  EdgeInsets.symmetric(horizontal: 16),
        itemCount: widget.availableTags.length + 1,
        separatorBuilder: (_, _) =>  SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            final isSelected = _selectedTag == null;
            return _TagChip(
              label: 'Semua',
              isSelected: isSelected,
              onTap: () => setState(() => _selectedTag = null),
            );
          }

          final tag = widget.availableTags[index - 1];
          final isSelected = _selectedTag == tag;
          return _TagChip(
            label: tag,
            isSelected: isSelected,
            onTap: () => setState(() => _selectedTag = tag),
          );
        },
      ),
    );
  }

  DateTime? _safeParseDate(dynamic value) {
    if (value == null) return null;
    try {
      return DateTime.parse(value.toString());
    } catch (_) {
      return null;
    }
  }

  String _formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return '${(diff.inDays / 7).floor()} minggu lalu';
  }
}

/// Premium pill tag chip for timeline filter.
class _TagChip extends StatefulWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

   _TagChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_TagChip> createState() => _TagChipState();
}

class _TagChipState extends State<_TagChip>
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
