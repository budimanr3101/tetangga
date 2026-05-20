import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgresChangeEvent, Supabase;

import 'package:tetangga_app/features/papan_warga/bloc/timeline_bloc.dart';
import 'package:tetangga_app/features/papan_warga/ui/widgets/post_card.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Main page for the Papan Warga (Community Board) module.
///
/// Displays pinned announcements (placeholder), tag filter chips,
/// post list with infinite scroll, FAB for new post, and pull-to-refresh.
class TimelinePage extends StatefulWidget {
  final List<String> availableTags;
  final VoidCallback? onCreatePost;
  final void Function(String postId)? onPostTap;

  const TimelinePage({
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
  String? _selectedTag;
  List<Map<String, dynamic>> _pinnedAnnouncements = [];
  DateTime? _lastAnnouncementLoad;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadPinnedAnnouncements();
    _subscribeToAnnouncements();
  }

  @override
  void didUpdateWidget(covariant TimelinePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only reload if data was loaded more than 30 seconds ago
    final now = DateTime.now();
    if (_lastAnnouncementLoad == null ||
        now.difference(_lastAnnouncementLoad!).inSeconds >= 30) {
      _loadPinnedAnnouncements();
    }
  }

  void _subscribeToAnnouncements() {
    // Subscribe to realtime changes on pengumuman_announcements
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
        setState(() => _pinnedAnnouncements = List<Map<String, dynamic>>.from(response));
        _lastAnnouncementLoad = DateTime.now();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      context.read<TimelineBloc>().add(const LoadMoreEvent());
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
      child: Column(
        children: [
          // Sticky: pinned announcements
          _buildAnnouncementsPlaceholder(),
          // Sticky: tag filter chips
          if (widget.availableTags.isNotEmpty)
            _buildTagFilters(),
          // Scrollable: post list
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async {
                context.read<TimelineBloc>().add(const RefreshTimelineEvent());
                await _loadPinnedAnnouncements();
              },
              child: BlocBuilder<TimelineBloc, TimelineState>(
                builder: (context, state) {
                  if (state is TimelineLoading) {
                    return const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    );
                  }

                  if (state is TimelineError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline, size: 48, color: AppColors.textTertiary),
                          const SizedBox(height: 8),
                          Text(
                            state.message,
                            style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  }

                  if (state is TimelineLoaded) {
                    final filteredPosts = _selectedTag == null
                        ? state.posts
                        : state.posts.where((p) => p.tag == _selectedTag).toList();

                    if (filteredPosts.isEmpty) {
                      return ListView(
                        children: [
                          const SizedBox(height: 80),
                          Center(
                            child: Column(
                              children: [
                                const Icon(Icons.article_outlined, size: 48, color: AppColors.textTertiary),
                                const SizedBox(height: 8),
                                Text(
                                  _selectedTag == null
                                      ? 'Belum ada postingan'
                                      : 'Tidak ada postingan "$_selectedTag"',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                                ),
                                const SizedBox(height: 4),
                                const Text('Jadi yang pertama!', style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                              ],
                            ),
                          ),
                        ],
                      );
                    }

                    return ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: filteredPosts.length + (state.hasMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= filteredPosts.length) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                            ),
                          );
                        }

                        final post = filteredPosts[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: PostCard(
                            post: post,
                            onTap: () => widget.onPostTap?.call(post.id),
                            onCommentTap: () => widget.onPostTap?.call(post.id),
                          ),
                        );
                      },
                    );
                  }

                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnnouncementsPlaceholder() {
    if (_pinnedAnnouncements.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: SizedBox(
        height: 130,
        child: PageView.builder(
          itemCount: _pinnedAnnouncements.length,
          controller: PageController(viewportFraction: 0.92),
          itemBuilder: (context, index) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _buildAnnouncementBanner(_pinnedAnnouncements[index]),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAnnouncementBanner(Map<String, dynamic> ann) {
    final title = ann['title'] as String? ?? '';
    final body = ann['body'] as String? ?? '';
    final priority = ann['priority'] as String? ?? 'normal';
    final createdAt = DateTime.parse(ann['created_at'] as String);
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
        break;
      case 'important':
        priorityColor = AppColors.secondary;
        priorityLabel = 'PENTING';
        break;
      default:
        priorityColor = AppColors.primary;
        priorityLabel = 'PENGUMUMAN';
    }

    return GestureDetector(
      onTap: () {
        _showAnnouncementDetail(context, ann);
      },
      child: Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: priorityColor, width: 4),
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Text content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('📌', style: TextStyle(fontSize: 11)),
                        const SizedBox(width: 4),
                        Text(
                          priorityLabel,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: priorityColor,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      body,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Spacer(),
                    Text(
                      '${_formatRelativeTime(createdAt)} · $authorName',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              // Image thumbnail (if available)
              if (imageUrl != null && imageUrl.isNotEmpty) ...[
                const SizedBox(width: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    imageUrl,
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      ),
    );
  }

  void _showAnnouncementDetail(BuildContext context, Map<String, dynamic> ann) {
    final title = ann['title'] as String? ?? '';
    final body = ann['body'] as String? ?? '';
    final priority = ann['priority'] as String? ?? 'normal';
    final createdAt = DateTime.parse(ann['created_at'] as String);
    final authorProfile = ann['profiles'] as Map<String, dynamic>?;
    final authorName = authorProfile?['display_name'] as String? ?? 'Admin';
    final attachments = ann['attachments'] as List<dynamic>? ?? [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        expand: false,
        builder: (_, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 20),
              // Priority badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (priority == 'urgent' ? AppColors.error : priority == 'important' ? AppColors.secondary : AppColors.primary).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  priority == 'urgent' ? 'DARURAT' : priority == 'important' ? 'PENTING' : 'PENGUMUMAN',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: priority == 'urgent' ? AppColors.error : priority == 'important' ? AppColors.secondary : AppColors.primary),
                ),
              ),
              const SizedBox(height: 12),
              Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              Text('$authorName · ${_formatRelativeTime(createdAt)}', style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
              const SizedBox(height: 16),
              // Attachment images
              if (attachments.isNotEmpty) ...[
                ...attachments.map((a) {
                  final attachment = a as Map<String, dynamic>;
                  final url = attachment['url'] as String? ?? '';
                  final type = attachment['type'] as String? ?? '';
                  if (type == 'image' && url.isNotEmpty) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          url,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            height: 120,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Center(child: Icon(Icons.broken_image_outlined, color: AppColors.textTertiary)),
                          ),
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                }),
              ],
              Text(body, style: const TextStyle(fontSize: 15, color: AppColors.textPrimary, height: 1.6)),
            ],
          ),
        ),
      ),
    );
  }  String _formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return '${(diff.inDays / 7).floor()} minggu lalu';
  }

  Widget _buildTagFilters() {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: widget.availableTags.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            // "Semua" chip
            final isSelected = _selectedTag == null;
            return GestureDetector(
              onTap: () {
                setState(() => _selectedTag = null);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary.withValues(alpha: 0.1)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected ? AppColors.primary : AppColors.border,
                  ),
                ),
                child: Text(
                  'Semua',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            );
          }

          final tag = widget.availableTags[index - 1];
          final isSelected = _selectedTag == tag;
          return GestureDetector(
            onTap: () {
              setState(() => _selectedTag = tag);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.1)
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? AppColors.primary : AppColors.border,
                ),
              ),
              child: Text(
                tag,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.textSecondary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
