import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tetangga_app/core/widgets/user_avatar.dart';
import 'package:tetangga_app/features/papan_warga/data/models/post_model.dart';
import 'package:tetangga_app/features/papan_warga/ui/image_viewer_page.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

class PostDetailPage extends StatefulWidget {
  final PostModel post;
  final bool isLiked;
  final int likeCount;
  final VoidCallback? onLikeTap;
  final VoidCallback? onShareTap;

  const PostDetailPage({
    super.key,
    required this.post,
    required this.isLiked,
    required this.likeCount,
    this.onLikeTap,
    this.onShareTap,
  });

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  final _commentKey = GlobalKey<_RealCommentSectionState>();
  int _commentCount = 0;
  late bool _isLiked;
  late int _likeCount;
  bool _likeToggling = false;

  PostModel get post => widget.post;
  VoidCallback? get onShareTap => widget.onShareTap;

  @override
  void initState() {
    super.initState();
    _commentCount = post.commentCount;
    _isLiked = widget.isLiked;
    _likeCount = widget.likeCount;
    _loadLikeStatus();
    _loadAdminStatus();
  }

  Future<void> _loadLikeStatus() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) return;

      // Check if current user liked this post
      final likeRow = await client
          .from('papan_warga_likes')
          .select('id')
          .eq('post_id', post.id)
          .eq('user_id', userId)
          .maybeSingle();

      // Get actual like count from DB
      final postRow = await client
          .from('papan_warga_posts')
          .select('like_count')
          .eq('id', post.id)
          .single();

      if (mounted) {
        setState(() {
          _isLiked = likeRow != null;
          _likeCount = postRow['like_count'] as int? ?? 0;
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleLike() async {
    if (_likeToggling) return;
    setState(() => _likeToggling = true);

    // Optimistic update
    final wasLiked = _isLiked;
    setState(() {
      _isLiked = !wasLiked;
      _likeCount += wasLiked ? -1 : 1;
      if (_likeCount < 0) _likeCount = 0;
    });

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;

      if (wasLiked) {
        // Unlike
        await client
            .from('papan_warga_likes')
            .delete()
            .eq('post_id', post.id)
            .eq('user_id', userId);
        try {
          await client.rpc('decrement_like_count', params: {'p_post_id': post.id});
        } catch (_) {}
      } else {
        // Like — need tenant_id
        final profile = await client
            .from('profiles')
            .select('tenant_id')
            .eq('id', userId)
            .single();

        await client.from('papan_warga_likes').insert({
          'tenant_id': profile['tenant_id'],
          'post_id': post.id,
          'user_id': userId,
        });
        try {
          await client.rpc('increment_like_count', params: {'p_post_id': post.id});
        } catch (_) {}
      }
    } catch (e) {
      // Revert on error
      if (mounted) {
        setState(() {
          _isLiked = wasLiked;
          _likeCount += wasLiked ? 1 : -1;
          if (_likeCount < 0) _likeCount = 0;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gagal: ${e.toString()}'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _likeToggling = false);
    }
  }

  /// Called when comments list loads — sync count from actual list.
  void _onCommentsLoaded(int actualCount) {
    if (actualCount != _commentCount) {
      setState(() => _commentCount = actualCount);
    }
  }

  void _onCommentSent() {
    _commentKey.currentState?._loadComments();
    // _onCommentsLoaded will be called after load completes and will sync the count.
  }

  bool _isAdminUser() {
    // Check cached roles from user metadata or profile
    // For simplicity, check via a synchronous flag loaded at init
    return _userIsAdmin;
  }

  bool _userIsAdmin = false;

  Future<void> _loadAdminStatus() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    final roles = await client
        .from('user_roles')
        .select('role_name')
        .eq('user_id', userId);

    final roleNames = (roles as List).map((r) => r['role_name'] as String).toList();
    if (mounted) {
      setState(() {
        _userIsAdmin = roleNames.contains('admin') || roleNames.contains('super_admin');
      });
    }
  }

  Future<void> _deletePost() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Hapus Postingan', style: TextStyle(color: AppColors.textPrimary)),
        content: const Text(
          'Yakin ingin menghapus postingan ini? Semua komentar juga akan dihapus.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await Supabase.instance.client.from('papan_warga_posts').delete().eq('id', post.id);
        if (mounted) {
          Navigator.of(context).pop(true); // Return true to indicate post was deleted
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menghapus: $e'), behavior: SnackBarBehavior.floating),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;
    final isPostAuthor = currentUserId == post.authorId;

    return Scaffold(
      
      appBar: AppBar(
        title: const Text('Detail Post'),
        actions: [
          if (isPostAuthor)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, size: 20),
              onSelected: (value) {
                if (value == 'delete') _deletePost();
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, size: 18, color: AppColors.error),
                      SizedBox(width: 8),
                      Text('Hapus Postingan', style: TextStyle(color: AppColors.error)),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Post card (same style as timeline)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(),
                        const SizedBox(height: 12),
                        _buildContent(),
                        if (post.images.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _buildImageGallery(),
                        ],
                        if (post.tag != null && post.tag!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _buildTagChip(),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Engagement row
                  _buildEngagementRow(),
                  const SizedBox(height: 16),
                  // Comments
                  _buildCommentSection(),
                ],
              ),
            ),
          ),
          _buildCommentInput(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        // Avatar — same as PostCard (gray circle with initial)
        Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.surfaceVariant,
          ),
          child: Center(
            child: Text(
              post.authorName.isNotEmpty
                  ? post.authorName[0].toUpperCase()
                  : '?',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: post.authorName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                TextSpan(
                  text: ' · ${post.authorUnit} · ${_formatRelativeTime(post.createdAt)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildContent() {
    if (post.content.isEmpty) return const SizedBox.shrink();
    return Text(
      post.content,
      style: const TextStyle(
        fontSize: 16,
        color: AppColors.textPrimary,
        height: 1.5,
      ),
    );
  }

  Widget _buildImageGallery() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Container(
          color: AppColors.surfaceVariant,
          child: post.images.length == 1
              ? _buildTappableImage(url: post.images[0], index: 0)
              : Row(
                  children: post.images.take(3).toList().asMap().entries.map((entry) {
                    final index = entry.key;
                    final url = entry.value;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: _buildTappableImage(url: url, index: index),
                      ),
                    );
                  }).toList(),
                ),
        ),
      ),
    );
  }

  Widget _buildTappableImage({required String url, required int index}) {
    return GestureDetector(
      onTap: () => openImageViewer(
        context,
        images: post.images,
        initialIndex: index,
        heroPrefix: 'post-${post.id}',
      ),
      child: Hero(
        tag: 'post-${post.id}-$index',
        child: Image.network(
          url,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return const Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            );
          },
          errorBuilder: (_, __, ___) => const Center(
            child: Icon(
              Icons.image_outlined,
              color: AppColors.textTertiary,
              size: 32,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTagChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        post.tag!,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _buildEngagementRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _engagementBtn(
            icon: _isLiked ? Icons.favorite : Icons.favorite_border,
            label: '$_likeCount',
            color: _isLiked ? AppColors.error : AppColors.textSecondary,
            onTap: _toggleLike,
          ),
          const SizedBox(width: 24),
          _engagementBtn(
            icon: Icons.chat_bubble_outline,
            label: '$_commentCount',
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 24),
          _engagementBtn(
            icon: Icons.share_outlined,
            label: 'Bagikan',
            color: AppColors.textSecondary,
            onTap: onShareTap,
          ),
        ],
      ),
    );
  }

  Widget _engagementBtn({
    required IconData icon,
    required String label,
    required Color color,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 13, color: color)),
        ],
      ),
    );
  }

  Widget _buildCommentSection() {
    return _RealCommentSection(
      key: _commentKey,
      postId: post.id,
      postAuthorId: post.authorId,
      isAdmin: _userIsAdmin,
      onLoaded: _onCommentsLoaded,
    );
  }

  Widget _buildCommentInput() {
    return _CommentInput(
      postId: post.id,
      onCommentSent: _onCommentSent,
    );
  }

  String _formatRelativeTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Baru saja';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} menit lalu';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} jam lalu';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} hari lalu';
    } else {
      return '${(difference.inDays / 7).floor()} minggu lalu';
    }
  }
}

/// Real comment section that loads from Supabase.
class _RealCommentSection extends StatefulWidget {
  final String postId;
  final String postAuthorId;
  final bool isAdmin;
  final void Function(int count)? onLoaded;
  const _RealCommentSection({super.key, required this.postId, required this.postAuthorId, this.isAdmin = false, this.onLoaded});

  @override
  State<_RealCommentSection> createState() => _RealCommentSectionState();
}

class _RealCommentSectionState extends State<_RealCommentSection> {
  List<Map<String, dynamic>> _comments = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadComments();
  }

  Future<void> _loadComments() async {
    try {
      final client = Supabase.instance.client;
      final response = await client
          .from('papan_warga_comments')
          .select('*, profiles!author_id(display_name, unit_label, avatar_url)')
          .eq('post_id', widget.postId)
          .order('created_at', ascending: true);

      if (mounted) {
        final list = List<Map<String, dynamic>>.from(response);
        setState(() {
          _comments = list;
          _isLoading = false;
        });
        widget.onLoaded?.call(list.length);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    if (_comments.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'Belum ada komentar',
          style: TextStyle(color: AppColors.textTertiary, fontSize: 14),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Komentar (${_comments.length})',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        ..._comments.map(_buildCommentItem),
      ],
    );
  }

  Widget _buildCommentItem(Map<String, dynamic> comment) {
    final profile = comment['profiles'] as Map<String, dynamic>?;
    final name = profile?['display_name'] as String? ?? 'Anonim';
    final unit = profile?['unit_label'] as String? ?? '';
    final avatarUrl = profile?['avatar_url'] as String?;
    final content = comment['content'] as String? ?? '';
    final createdAt = DateTime.parse(comment['created_at'] as String);
    final commentId = comment['id'] as String;
    final commentAuthorId = comment['author_id'] as String?;

    final currentUserId = Supabase.instance.client.auth.currentUser?.id;
    // Only the comment author can delete their own comment
    final canDelete = currentUserId == commentAuthorId;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(
            imageUrl: avatarUrl,
            name: name,
            size: 32,
            fontSize: 13,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: name,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            TextSpan(
                              text: ' · $unit · ${_formatTime(createdAt)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (canDelete)
                      GestureDetector(
                        onTap: () => _deleteComment(commentId),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.close, size: 14, color: AppColors.textTertiary),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  content,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteComment(String commentId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Hapus Komentar', style: TextStyle(color: AppColors.textPrimary)),
        content: const Text('Yakin ingin menghapus komentar ini?', style: TextStyle(color: AppColors.textSecondary)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await Supabase.instance.client.from('papan_warga_comments').delete().eq('id', commentId);
        _loadComments();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
        }
      }
    }
  }

  String _formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return '${(diff.inDays / 7).floor()} minggu lalu';
  }
}

/// Comment input that posts to Supabase.
class _CommentInput extends StatefulWidget {
  final String postId;
  final VoidCallback? onCommentSent;
  const _CommentInput({required this.postId, this.onCommentSent});

  @override
  State<_CommentInput> createState() => _CommentInputState();
}

class _CommentInputState extends State<_CommentInput> {
  final _controller = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _sendComment() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() => _isSending = true);

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client
          .from('profiles')
          .select('tenant_id')
          .eq('id', userId)
          .single();

      await client.from('papan_warga_comments').insert({
        'tenant_id': profile['tenant_id'],
        'post_id': widget.postId,
        'author_id': userId,
        'content': text,
      });

      // Increment comment_count on the post (best effort, don't fail if RPC missing)
      try {
        await client.rpc('increment_comment_count', params: {
          'p_post_id': widget.postId,
        });
      } catch (_) {
        // Ignore — UI will sync from actual comment list
      }

      _controller.clear();
      widget.onCommentSent?.call();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gagal: ${e.toString()}'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Tulis komentar...',
                hintStyle: const TextStyle(color: AppColors.textTertiary, fontSize: 14),
                filled: true,
                fillColor: AppColors.surfaceVariant,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.primary),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: _isSending ? null : _sendComment,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: _isSending
                  ? const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))
                  : const Icon(Icons.send, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
