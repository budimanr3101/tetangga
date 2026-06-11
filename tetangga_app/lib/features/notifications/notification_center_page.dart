import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/features/laporan_darurat/laporan_detail_page.dart';
import 'package:tetangga_app/features/papan_warga/data/models/post_model.dart';
import 'package:tetangga_app/features/papan_warga/ui/post_detail_page.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// In-app notification center.
///
/// Shows all notifications for the current user with read/unread status.
/// Tapping marks as read. Pull to refresh.
class NotificationCenterPage extends StatefulWidget {
   NotificationCenterPage({super.key});

  @override
  State<NotificationCenterPage> createState() => _NotificationCenterPageState();
}

class _NotificationCenterPageState extends State<NotificationCenterPage> {
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;
  RealtimeChannel? _realtimeChannel;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _subscribeToRealtime();
  }

  @override
  void dispose() {
    _realtimeChannel?.unsubscribe();
    super.dispose();
  }

  void _subscribeToRealtime() {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    _realtimeChannel = client
        .channel('notifications_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'recipient_id',
            value: userId,
          ),
          callback: (payload) {
            // New notification arrived — reload list
            if (mounted) _loadNotifications();
          },
        )
        .subscribe();
  }

  Future<void> _loadNotifications() async {
    try {
      final client = Supabase.instance.client;
      final response = await client
          .from('notifications')
          .select()
          .order('created_at', ascending: false)
          .limit(50);
      if (mounted) {
        setState(() {
          _notifications = List<Map<String, dynamic>>.from(response);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsRead(String notifId) async {
    try {
      await Supabase.instance.client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', notifId);
      await _loadNotifications();
    } catch (_) {}
  }

  Future<void> _markAllAsRead() async {
    try {
      final userId = Supabase.instance.client.auth.currentUser!.id;
      await Supabase.instance.client
          .from('notifications')
          .update({'is_read': true})
          .eq('recipient_id', userId)
          .eq('is_read', false);
      await _loadNotifications();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _notifications.where((n) => !(n['is_read'] as bool)).length;

    return Scaffold(
      appBar: AppBar(
        title:  Text('Notifikasi'),
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: _markAllAsRead,
              child:  Text('Baca Semua', style: TextStyle(fontSize: 13)),
            ),
        ],
      ),
      body: _isLoading
          ?  Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
          : _notifications.isEmpty
              ?  Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.notifications_none, size: 48, color: Theme.of(context).hintColor),
                      SizedBox(height: 8),
                      Text('Belum ada notifikasi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface)),
                      SizedBox(height: 4),
                      Text('Notifikasi akan muncul di sini', style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadNotifications,
                  color: AppColors.primary,
                  child: ListView.separated(
                    padding:  EdgeInsets.all(16),
                    itemCount: _notifications.length,
                    separatorBuilder: (_, __) =>  SizedBox(height: 6),
                    itemBuilder: (_, i) => _buildNotifItem(_notifications[i]),
                  ),
                ),
    );
  }

  Widget _buildNotifItem(Map<String, dynamic> notif) {
    final type = notif['type'] as String;
    final title = notif['title'] as String;
    final body = notif['body'] as String;
    final isRead = notif['is_read'] as bool;
    final createdAt = DateTime.parse(notif['created_at'] as String);
    final notifId = notif['id'] as String;
    final data = notif['data'] is Map<String, dynamic>
        ? notif['data'] as Map<String, dynamic>
        : <String, dynamic>{};

    final IconData icon;
    final Color iconColor;
    switch (type) {
      case 'comment':
        icon = Icons.chat_bubble_outline;
        iconColor = AppColors.primary;
        break;
      case 'announcement':
        icon = Icons.campaign_outlined;
        iconColor = AppColors.secondary;
        break;
      case 'report':
        icon = Icons.warning_amber;
        iconColor = AppColors.error;
        break;
      case 'like':
        icon = Icons.favorite_border;
        iconColor = AppColors.error;
        break;
      case 'iuran_reminder':
        icon = Icons.account_balance_wallet_outlined;
        iconColor = AppColors.info;
        break;
      default:
        icon = Icons.notifications_outlined;
        iconColor = Theme.of(context).colorScheme.onSurfaceVariant;
    }

    return GestureDetector(
      onTap: () async {
        if (!isRead) await _markAsRead(notifId);
        if (!mounted) return;
        _navigateToContent(type, data);
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding:  EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isRead ? Theme.of(context).colorScheme.surfaceContainerHighest : AppColors.primary.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isRead ? Theme.of(context).dividerColor : AppColors.primary.withValues(alpha: 0.2)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconColor.withValues(alpha: 0.12),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
             SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isRead ? FontWeight.w400 : FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                   SizedBox(height: 2),
                  Text(
                    body,
                    style:  TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                   SizedBox(height: 4),
                  Text(
                    _formatTime(createdAt),
                    style:  TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
                  ),
                ],
              ),
            ),
            if (!isRead)
              Container(
                width: 8,
                height: 8,
                margin:  EdgeInsets.only(top: 4),
                decoration:  BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _navigateToContent(String type, Map<String, dynamic> data) async {
    if (type == 'comment' || type == 'like') {
      final postId = data['post_id'] as String?;
      if (postId == null || postId == 'test') return;

      try {
        final client = Supabase.instance.client;
        final response = await client
            .from('papan_warga_posts')
            .select('*, profiles!author_id(display_name, unit_label, avatar_url)')
            .eq('id', postId)
            .maybeSingle();

        if (response != null && mounted) {
          final row = response;
          final profile = row['profiles'] as Map<String, dynamic>?;
          row['author_name'] = profile?['display_name'] ?? 'Anonim';
          row['author_unit'] = profile?['unit_label'] ?? '';
          row['author_avatar_url'] = profile?['avatar_url'];
          final post = PostModel.fromJson(row);

          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PostDetailPage(
                post: post,
                isLiked: false,
                likeCount: post.likeCount,
              ),
            ),
          );
        }
      } catch (_) {}
    } else if (type == 'report') {
      final reportId = data['report_id'] as String?;
      if (reportId == null || reportId == 'new' || reportId.isEmpty) return;

      try {
        final client = Supabase.instance.client;
        final response = await client
            .from('laporan_darurat')
            .select('*, profiles!reporter_id(display_name, unit_label)')
            .eq('id', reportId)
            .maybeSingle();

        if (response != null && mounted) {
          // Check if current user is admin/super_admin/security
          final userId = client.auth.currentUser!.id;
          final roles = await client
              .from('user_roles')
              .select('role_name')
              .eq('user_id', userId);
          final roleNames = (roles as List).map((r) => r['role_name'] as String).toList();
          final isAdmin = roleNames.contains('admin') || roleNames.contains('super_admin') || roleNames.contains('security');

          if (!mounted) return;

          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => LaporanDetailPage(
                report: response,
                isAdmin: isAdmin,
              ),
            ),
          );
        }
      } catch (_) {}
    }
    // For announcement/iuran_reminder — just mark as read (no detail page needed)
  }

  String _formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    return '${diff.inDays} hari lalu';
  }
}
