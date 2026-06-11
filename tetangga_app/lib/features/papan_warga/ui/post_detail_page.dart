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
  final bool isAdmin;
  final VoidCallback? onLikeTap;

   PostDetailPage({
    super.key,
    required this.post,
    required this.isLiked,
    required this.likeCount,
    this.isAdmin = false,
    this.onLikeTap,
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

  @override
  void initState() {
    super.initState();
    _commentCount = post.commentCount;
    _isLiked = widget.isLiked;
    _likeCount = widget.likeCount;
    _loadLikeStatus();
  }

  Future<void> _loadLikeStatus() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) return;

      final likeRow = await client
          .from('papan_warga_likes')
          .select('id')
          .eq('post_id', post.id)
          .eq('user_id', userId)
          .maybeSingle();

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
        await client.from('papan_warga_likes').delete().eq('post_id', post.id).eq('user_id', userId);
        try {
          await client.rpc('decrement_like_count', params: {'p_post_id': post.id});
        } catch (_) {}
      } else {
        final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();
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

  void _onCommentsLoaded(int actualCount) {
    if (actualCount != _commentCount) {
      setState(() => _commentCount = actualCount);
    }
  }

  void _onCommentSent() {
    _commentKey.currentState?._loadComments();
  }

  Future<void> _deletePost() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title:  Row(
          children: [
            Icon(Icons.delete_outline, color: AppColors.error, size: 24),
            SizedBox(width: 8),
            Text('Hapus Postingan', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 18, fontWeight: FontWeight.w700)),
          ],
        ),
        content:  Text(
          'Yakin ingin menghapus postingan ini? Semua komentar juga akan dihapus.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child:  Text('Batal', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          GestureDetector(
            onTap: () => Navigator.of(ctx).pop(true),
            child: Container(
              padding:  EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.error,
                borderRadius: BorderRadius.circular(12),
              ),
              child:  Text('Hapus', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await Supabase.instance.client.from('papan_warga_posts').delete().eq('id', post.id);
        if (mounted) Navigator.of(context).pop(true);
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
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title:  Text('Detail Post', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        leading: IconButton(
          icon: Container(
            padding:  EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child:  Icon(Icons.arrow_back_ios_new, size: 16),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (isPostAuthor)
            PopupMenuButton<String>(
              icon: Container(
                padding:  EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child:  Icon(Icons.more_vert, size: 18),
              ),
              onSelected: (value) {
                if (value == 'delete') _deletePost();
              },
              itemBuilder: (_) => [
                 PopupMenuItem(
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
           SizedBox(width: 16),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding:  EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Main post card
                  Container(
                    padding:  EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(),
                         SizedBox(height: 16),
                        _buildContent(),
                        if (post.images.isNotEmpty) ...[
                           SizedBox(height: 16),
                          _buildImageGallery(),
                        ],
                        if (post.tag != null && post.tag!.isNotEmpty) ...[
                           SizedBox(height: 14),
                          _buildTagChip(),
                        ],
                      ],
                    ),
                  ),
                   SizedBox(height: 12),
                  // Engagement row
                  _buildEngagementRow(),
                   SizedBox(height: 20),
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.3), width: 2),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.08),
                blurRadius: 10,
                spreadRadius: 1,
              ),
            ],
          ),
          child: UserAvatar(
            imageUrl: post.authorAvatarUrl,
            name: post.authorName,
            size: 44,
            fontSize: 18,
          ),
        ),
         SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                post.authorName,
                style:  TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
              ),
               SizedBox(height: 2),
              Text(
                '${post.authorUnit} · ${_formatRelativeTime(post.createdAt)}',
                style:  TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContent() {
    if (post.content.isEmpty) return  SizedBox.shrink();
    return Text(
      post.content,
      style:  TextStyle(
        fontSize: 16,
        color: Theme.of(context).colorScheme.onSurface,
        height: 1.6,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  Widget _buildImageGallery() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: post.images.length == 1
            ? AspectRatio(
                aspectRatio: 16 / 9,
                child: _buildTappableImage(url: post.images[0], index: 0),
              )
            : Row(
                children: post.images.take(3).toList().asMap().entries.map((entry) {
                  final index = entry.key;
                  final url = entry.value;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: index < post.images.take(3).length - 1 ? 4 : 0),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: _buildTappableImage(url: url, index: index),
                      ),
                    ),
                  );
                }).toList(),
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
            return Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
                value: progress.expectedTotalBytes != null
                    ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                    : null,
              ),
            );
          },
          errorBuilder: (ctx, err, stack) => Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child:  Center(
              child: Icon(Icons.image_outlined, color: Theme.of(context).hintColor, size: 32),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTagChip() {
    return Container(
      padding:  EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.15)),
      ),
      child: Text(
        '#${post.tag!}',
        style:  TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
    );
  }

  Widget _buildEngagementRow() {
    return Container(
      padding:  EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          _engagementBtn(
            icon: _isLiked ? Icons.favorite : Icons.favorite_border,
            label: '$_likeCount',
            color: _isLiked ? AppColors.error : Theme.of(context).colorScheme.onSurfaceVariant,
            bgColor: _isLiked ? AppColors.error.withValues(alpha: 0.08) : AppColors.surfaceVariant,
            onTap: _toggleLike,
          ),
           SizedBox(width: 16),
          _engagementBtn(
            icon: Icons.chat_bubble_outline,
            label: '$_commentCount',
            color: AppColors.info,
            bgColor: AppColors.info.withValues(alpha: 0.08),
            onTap: () => FocusScope.of(context).requestFocus(FocusNode()),
          ),
        ],
      ),
    );
  }

  Widget _engagementBtn({
    required IconData icon,
    required String label,
    required Color color,
    required Color bgColor,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding:  EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
             SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentSection() {
    return _RealCommentSection(
      key: _commentKey,
      postId: post.id,
      postAuthorId: post.authorId,
      isAdmin: widget.isAdmin,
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
    if (difference.inMinutes < 1) return 'Baru saja';
    if (difference.inMinutes < 60) return '${difference.inMinutes} menit';
    if (difference.inHours < 24) return '${difference.inHours} jam';
    if (difference.inDays < 7) return '${difference.inDays} hari';
    return '${(difference.inDays / 7).floor()} minggu';
  }
}

/// Real comment section that loads from Supabase.
class _RealCommentSection extends StatefulWidget {
  final String postId;
  final String postAuthorId;
  final bool isAdmin;
  final void Function(int count)? onLoaded;

   _RealCommentSection({
    super.key,
    required this.postId,
    required this.postAuthorId,
    this.isAdmin = false,
    this.onLoaded,
  });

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

  Widget _stagger(int index, Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 300 + (index * 50)),
      curve: Curves.easeOutCubic,
      builder: (context, value, childWidget) {
        return Transform.translate(
          offset: Offset(0, 10 * (1 - value)),
          child: Opacity(opacity: value, child: childWidget),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return  Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
      );
    }

    if (_comments.isEmpty) {
      return Center(
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Theme.of(context).hintColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child:  Icon(Icons.chat_bubble_outline, color: Theme.of(context).hintColor, size: 28),
            ),
             SizedBox(height: 12),
             Text(
              'Belum ada komentar',
              style: TextStyle(color: Theme.of(context).hintColor, fontSize: 14, fontWeight: FontWeight.w600),
            ),
             SizedBox(height: 4),
             Text(
              'Jadilah yang pertama berkomentar',
              style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section label
        Row(
          children: [
            Container(
              width: 3,
              height: 14,
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(2)),
            ),
             SizedBox(width: 8),
            Text(
              'Komentar (${_comments.length})',
              style:  TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ],
        ),
         SizedBox(height: 16),
        ..._comments.asMap().entries.map((e) => _stagger(e.key, _buildCommentItem(e.value))),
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
    final canDelete = currentUserId == commentAuthorId;

    return Container(
      margin:  EdgeInsets.only(bottom: 12),
      padding:  EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(imageUrl: avatarUrl, name: name, size: 36, fontSize: 14),
           SizedBox(width: 12),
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
                              style:  TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
                            ),
                            TextSpan(
                              text: ' · $unit · ${_formatTime(createdAt)}',
                              style:  TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurfaceVariant),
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
                        child: Container(
                          padding:  EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child:  Icon(Icons.delete_outline, size: 14, color: AppColors.error),
                        ),
                      ),
                  ],
                ),
                 SizedBox(height: 8),
                Text(
                  content,
                  style:  TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface, height: 1.5),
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
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title:  Row(
          children: [
            Icon(Icons.delete_outline, color: AppColors.error, size: 22),
            SizedBox(width: 8),
            Text('Hapus Komentar', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 18, fontWeight: FontWeight.w700)),
          ],
        ),
        content:  Text('Yakin ingin menghapus komentar ini?', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child:  Text('Batal', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
          GestureDetector(
            onTap: () => Navigator.of(ctx).pop(true),
            child: Container(
              padding:  EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(color: AppColors.error, borderRadius: BorderRadius.circular(12)),
              child:  Text('Hapus', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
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
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit';
    if (diff.inHours < 24) return '${diff.inHours} jam';
    if (diff.inDays < 7) return '${diff.inDays} hari';
    return '${(diff.inDays / 7).floor()} minggu';
  }
}

/// Comment input that posts to Supabase.
class _CommentInput extends StatefulWidget {
  final String postId;
  final VoidCallback? onCommentSent;

   _CommentInput({required this.postId, this.onCommentSent});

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
      final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();

      await client.from('papan_warga_comments').insert({
        'tenant_id': profile['tenant_id'],
        'post_id': widget.postId,
        'author_id': userId,
        'content': text,
      });

      try {
        await client.rpc('increment_comment_count', params: {'p_post_id': widget.postId});
      } catch (_) {}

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
      padding:  EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        border:  Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                style:  TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Tulis komentar...',
                  hintStyle:  TextStyle(color: Theme.of(context).hintColor, fontSize: 14),
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:  BorderSide(color: AppColors.primary, width: 1),
                  ),
                  contentPadding:  EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
              ),
            ),
             SizedBox(width: 12),
            GestureDetector(
              onTap: _isSending ? null : _sendComment,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: _isSending
                    ?  Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))
                    :  Icon(Icons.send, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
