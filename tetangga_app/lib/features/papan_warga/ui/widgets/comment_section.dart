import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/core/auth/auth_context.dart';
import 'package:tetangga_app/features/papan_warga/bloc/comment_bloc.dart';
import 'package:tetangga_app/features/papan_warga/data/models/comment_model.dart';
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
  } else {
    return '${difference.inDays} hari lalu';
  }
}

/// Widget showing comments list for a post with input field for new comments.
class CommentSection extends StatefulWidget {
  final String postId;
  final String? postAuthorId;
  final AuthContext authContext;

   CommentSection({
    super.key,
    required this.postId,
    this.postAuthorId,
    required this.authContext,
  });

  @override
  State<CommentSection> createState() => _CommentSectionState();
}

class _CommentSectionState extends State<CommentSection> {
  final _commentController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Comments list
        Expanded(
          child: BlocBuilder<CommentBloc, CommentState>(
            builder: (context, state) {
              if (state is CommentsLoading) {
                return  Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                );
              }

              if (state is CommentsError) {
                return Center(
                  child: Text(
                    state.message,
                    style:  TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }

              if (state is CommentsLoaded) {
                if (state.comments.isEmpty) {
                  return  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 48,
                          color: Theme.of(context).hintColor,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Belum ada komentar',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Jadi yang pertama berkomentar!',
                          style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding:  EdgeInsets.all(16),
                  itemCount: state.comments.length,
                  separatorBuilder: (_, _) =>  SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    return _CommentItem(
                      comment: state.comments[index],
                      canDelete: _canDeleteComment(state.comments[index]),
                      onDelete: () => _deleteComment(state.comments[index]),
                    );
                  },
                );
              }

              return  SizedBox.shrink();
            },
          ),
        ),
        // Input field
        Container(
          padding:  EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration:  BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            border: Border(
              top: BorderSide(color: Theme.of(context).dividerColor),
            ),
          ),
          child: SafeArea(
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentController,
                    decoration:  InputDecoration(
                      hintText: 'Tulis komentar...',
                      hintStyle: TextStyle(color: Theme.of(context).hintColor),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(8)),
                        borderSide: BorderSide(color: Theme.of(context).dividerColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(8)),
                        borderSide: BorderSide(color: Theme.of(context).dividerColor),
                      ),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      isDense: true,
                    ),
                    maxLines: 3,
                    minLines: 1,
                  ),
                ),
                 SizedBox(width: 8),
                SizedBox(
                  width: 44,
                  height: 44,
                  child: IconButton(
                    onPressed: _submitComment,
                    icon:  Icon(
                      Icons.send,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  bool _canDeleteComment(CommentModel comment) {
    // Post author or admin/super_admin can delete
    final isCommentAuthor = comment.authorId == widget.authContext.userId;
    final isAdmin = widget.authContext.hasRole('admin') ||
        widget.authContext.hasRole('super_admin');
    return isCommentAuthor || isAdmin;
  }

  void _deleteComment(CommentModel comment) {
    context.read<CommentBloc>().add(DeleteCommentEvent(
          commentId: comment.id,
          postId: widget.postId,
          commentAuthorId: comment.authorId,
        ));
  }

  void _submitComment() {
    final content = _commentController.text.trim();
    if (content.isEmpty) return;

    context.read<CommentBloc>().add(AddCommentEvent(
          postId: widget.postId,
          content: content,
          postAuthorId: widget.postAuthorId,
        ));

    _commentController.clear();
  }
}

/// A single comment item widget.
class _CommentItem extends StatelessWidget {
  final CommentModel comment;
  final bool canDelete;
  final VoidCallback onDelete;

   _CommentItem({
    required this.comment,
    required this.canDelete,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Avatar
        Container(
          width: 32,
          height: 32,
          decoration:  BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
          child: Center(
            child: Text(
              comment.authorName.isNotEmpty
                  ? comment.authorName[0].toUpperCase()
                  : '?',
              style:  TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
         SizedBox(width: 8),
        // Content
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    comment.authorName,
                    style:  TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                   SizedBox(width: 4),
                  Text(
                    '· ${comment.authorUnit} · ${_formatRelativeTime(comment.createdAt)}',
                    style:  TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                ],
              ),
               SizedBox(height: 4),
              Text(
                comment.content,
                style:  TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).colorScheme.onSurface,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        // Delete button
        if (canDelete)
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton(
              onPressed: onDelete,
              icon:  Icon(
                Icons.delete_outline,
                size: 18,
                color: Theme.of(context).hintColor,
              ),
            ),
          ),
      ],
    );
  }
}
