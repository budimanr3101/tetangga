import 'package:flutter/material.dart';

import 'package:tetangga_app/features/papan_warga/data/models/post_model.dart';
import 'package:tetangga_app/features/papan_warga/ui/image_viewer_page.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Formats a [DateTime] into a relative timestamp string in Bahasa Indonesia.
String _formatRelativeTime(DateTime dateTime) {
  final now = DateTime.now();
  final difference = now.difference(dateTime);

  if (difference.inMinutes < 1) {
    return 'Baru saja';
  } else if (difference.inMinutes < 60) {
    return '${difference.inMinutes} menit lalu';
  } else if (difference.inHours < 24) {
    return '${difference.inHours} jam lalu';
  } else if (difference.inDays == 1) {
    return 'Kemarin';
  } else if (difference.inDays < 7) {
    return '${difference.inDays} hari lalu';
  } else if (difference.inDays < 30) {
    final weeks = (difference.inDays / 7).floor();
    return '$weeks minggu lalu';
  } else {
    final months = (difference.inDays / 30).floor();
    return '$months bulan lalu';
  }
}

/// Premium card widget displaying a single post in the timeline.
///
/// Features glassmorphism-like surface, premium shadows,
/// refined footer actions, and hero image transitions.
class PostCard extends StatefulWidget {
  final PostModel post;
  final VoidCallback? onTap;
  final VoidCallback? onCommentTap;
  final VoidCallback? onLikeTap;
  final VoidCallback? onShareTap;
  final bool isLiked;
  final int likeCount;

   PostCard({
    super.key,
    required this.post,
    this.onTap,
    this.onCommentTap,
    this.onLikeTap,
    this.onShareTap,
    this.isLiked = false,
    this.likeCount = 0,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressController;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration:  Duration(milliseconds: 100),
      lowerBound: 0.96,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  void _onTapDown(_) {
    _pressController.animateTo(0.96, duration:  Duration(milliseconds: 80));
  }

  void _onTapUp(_) {
    _pressController.animateTo(1.0, duration:  Duration(milliseconds: 150), curve: Curves.easeOut);
  }

  void _onTapCancel() {
    _pressController.animateTo(1.0, duration:  Duration(milliseconds: 150), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      child: AnimatedBuilder(
        animation: _pressController,
        builder: (context, child) {
          return Transform.scale(
            scale: _pressController.value,
            child: child,
          );
        },
        child: Container(
          padding:  EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.06),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 16,
                spreadRadius: -4,
                offset:  Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
               SizedBox(height: 12),
              _buildContent(),
              if (widget.post.images.isNotEmpty) ...[
                 SizedBox(height: 12),
                _buildImageGrid(context),
              ],
               SizedBox(height: 12),
              _buildFooter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        // Avatar with ring
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.08),
              width: 1.5,
            ),
            image: widget.post.authorAvatarUrl != null
                ? DecorationImage(
                    image: NetworkImage(widget.post.authorAvatarUrl!),
                    fit: BoxFit.cover,
                  )
                : null,
          ),
          child: widget.post.authorAvatarUrl == null
              ? Center(
                  child: Text(
                    widget.post.authorName.isNotEmpty
                        ? widget.post.authorName[0].toUpperCase()
                        : '?',
                    style:  TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : null,
        ),
         SizedBox(width: 10),
        // Name, unit, timestamp
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.post.authorName,
                style:  TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                  letterSpacing: -0.2,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
               SizedBox(height: 1),
              Text(
                '${widget.post.authorUnit} · ${_formatRelativeTime(widget.post.createdAt)}',
                style:  TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).hintColor,
                  height: 1.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContent() {
    if (widget.post.content.isEmpty) return  SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final textSpan = TextSpan(
          text: widget.post.content,
          style:  TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            color: Theme.of(context).colorScheme.onSurface,
            height: 1.5,
          ),
        );

        final textPainter = TextPainter(
          text: textSpan,
          maxLines: 5,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: constraints.maxWidth);

        final isOverflowing = textPainter.didExceedMaxLines;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.post.content,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style:  TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: Theme.of(context).colorScheme.onSurface,
                height: 1.5,
              ),
            ),
            if (isOverflowing)
              Padding(
                padding:  EdgeInsets.only(top: 6),
                child: Container(
                  padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child:  Text(
                    'Selengkapnya',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildImageGrid(BuildContext context) {
    final imageCount = widget.post.images.length;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: imageCount == 1
            ? _buildTappableImage(context, widget.post.images[0], 0)
            : _buildMultipleImages(context),
      ),
    );
  }

  Widget _buildTappableImage(BuildContext context, String imageUrl, int index) {
    return GestureDetector(
      onTap: () => openImageViewer(
        context,
        images: widget.post.images,
        initialIndex: index,
        heroPrefix: 'card-${widget.post.id}',
      ),
      child: Hero(
        tag: 'card-${widget.post.id}-$index',
        child: Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Image.network(
            imageUrl,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Center(
              child: Icon(
                Icons.broken_image_outlined,
                size: 32,
                color: Theme.of(context).hintColor.withValues(alpha: 0.5),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMultipleImages(BuildContext context) {
    final images = widget.post.images.take(3).toList();
    if (images.length == 2) {
      return Row(
        children: images.asMap().entries.map((entry) {
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: entry.key == 0 ? 2 : 0),
              child: _buildTappableImage(context, entry.value, entry.key),
            ),
          );
        }).toList(),
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 2,
          child: _buildTappableImage(context, images[0], 0),
        ),
         SizedBox(width: 2),
        Expanded(
          flex: 1,
          child: Column(
            children: [
              Expanded(
                child: _buildTappableImage(context, images[1], 1),
              ),
               SizedBox(height: 2),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildTappableImage(context, images[2], 2),
                    if (widget.post.images.length > 3)
                      Container(
                        color: Colors.black.withValues(alpha: 0.5),
                        child: Center(
                          child: Text(
                            '+${widget.post.images.length - 3}',
                            style:  TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFooter() {
    return Container(
      padding:  EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.06),
          ),
        ),
      ),
      child: Row(
        children: [
          // Tag chip
          if (widget.post.tag != null && widget.post.tag!.isNotEmpty)
            Container(
              padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                widget.post.tag!,
                style:  TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
           Spacer(),
          // Like button
          _buildActionButton(
            icon: widget.post.isLiked
                ? Icons.favorite
                : Icons.favorite_border,
            label: '${widget.post.likeCount}',
            color: widget.post.isLiked
                ? AppColors.error
                : Theme.of(context).colorScheme.onSurfaceVariant,
            onTap: widget.onLikeTap,
          ),
          _buildActionButton(
            icon: Icons.chat_bubble_outline,
            label: '${widget.post.commentCount}',
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            onTap: widget.onCommentTap,
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String? label,
    required Color color,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin:  EdgeInsets.only(left: 4),
        padding:  EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: Colors.transparent,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            if (label != null) ...[
               SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
