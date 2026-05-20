import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/modules/feature_module.dart';
import 'package:tetangga_app/core/modules/module_notification_type.dart';
import 'package:tetangga_app/core/modules/module_permission.dart';
import 'package:tetangga_app/core/widgets/user_avatar.dart';
import 'package:tetangga_app/features/papan_warga/bloc/timeline_bloc.dart';
import 'package:tetangga_app/features/papan_warga/data/post_repository.dart';
import 'package:tetangga_app/features/papan_warga/ui/create_post_page.dart';
import 'package:tetangga_app/features/papan_warga/ui/post_detail_page.dart';
import 'package:tetangga_app/features/papan_warga/ui/search_page.dart';
import 'package:tetangga_app/features/papan_warga/ui/timeline_page.dart';
import 'package:tetangga_app/features/notifications/notification_center_page.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Papan Warga (Community Board) feature module.
///
/// Provides a community timeline where residents can post updates,
/// share information, and interact through comments.
class PapanWargaModule implements FeatureModule {
  CoreServices? _services;

  @override
  String get moduleId => 'papan_warga';

  @override
  String get displayName => 'Beranda';

  @override
  String get version => '1.0.0';

  @override
  List<String> get dependencies => [];

  @override
  IconData get icon => Icons.home_outlined;

  /// Active icon for navigation (filled variant).
  IconData get activeIcon => Icons.home;

  @override
  String get routePath => '/beranda';

  @override
  List<ModulePermission> get permissions => const [
        ModulePermission(
          permissionId: 'create_post',
          displayName: 'Buat Postingan',
          description: 'Membuat postingan baru di Papan Warga',
          defaultRoles: ['warga', 'pengurus', 'admin', 'super_admin'],
        ),
        ModulePermission(
          permissionId: 'delete_post',
          displayName: 'Hapus Postingan',
          description: 'Menghapus postingan di Papan Warga',
          defaultRoles: ['admin', 'super_admin'],
        ),
        ModulePermission(
          permissionId: 'delete_comment',
          displayName: 'Hapus Komentar',
          description: 'Menghapus komentar di Papan Warga',
          defaultRoles: ['admin', 'super_admin'],
        ),
      ];

  @override
  List<ModuleNotificationType> get notificationTypes => const [
        ModuleNotificationType(
          typeId: 'new_comment',
          displayName: 'Komentar Baru',
        ),
      ];

  @override
  Future<void> initialize(CoreServices services) async {
    _services = services;
  }

  @override
  Widget buildRoot(BuildContext context) {
    final services = _services!;
    return _BerandaPage(services: services);
  }

  @override
  Future<void> dispose() async {
    _services = null;
  }
}

/// Beranda page with live profile data in AppBar.
class _BerandaPage extends StatefulWidget {
  final CoreServices services;
  const _BerandaPage({required this.services});

  @override
  State<_BerandaPage> createState() => _BerandaPageState();
}

class _BerandaPageState extends State<_BerandaPage> {
  late final PostRepository _postRepository;
  late final TimelineBloc _timelineBloc;
  String _displayName = '';
  String? _avatarUrl;
  List<String> _availableTags = [];
  int _unreadNotifCount = 0;

  @override
  void initState() {
    super.initState();
    _postRepository = PostRepository(widget.services.supabase);
    _timelineBloc = TimelineBloc(postRepository: _postRepository)
      ..add(const LoadTimelineEvent());
    _displayName = widget.services.authContext.displayName;
    _loadProfile();
    _loadTags();
    _loadUnreadCount();
  }

  Future<void> _loadProfile() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client
          .from('profiles')
          .select('display_name, avatar_url')
          .eq('id', userId)
          .single();
      if (mounted) {
        setState(() {
          _displayName = profile['display_name'] as String? ?? _displayName;
          _avatarUrl = profile['avatar_url'] as String?;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadTags() async {
    try {
      final client = Supabase.instance.client;
      final response = await client
          .from('papan_warga_tags')
          .select('name')
          .eq('is_active', true)
          .order('sort_order', ascending: true);
      if (mounted) {
        setState(() {
          _availableTags = (response as List<dynamic>)
              .map((t) => t['name'] as String)
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadUnreadCount() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final response = await client
          .from('notifications')
          .select('id')
          .eq('recipient_id', userId)
          .eq('is_read', false);
      if (mounted) {
        setState(() => _unreadNotifCount = (response as List).length);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _timelineBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tenantName = widget.services.tenantConfig.name;

    return BlocProvider.value(
      value: _timelineBloc,
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                // Avatar in AppBar
                UserAvatar(
                  imageUrl: _avatarUrl,
                  name: _displayName,
                  size: 36,
                  fontSize: 15,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Halo, $_displayName 👋',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        tenantName,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            toolbarHeight: 64,
            actions: [
              IconButton(
                icon: const Icon(Icons.search_outlined),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SearchPage(availableTags: _availableTags),
                    ),
                  );
                },
              ),
              Stack(
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications_outlined),
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const NotificationCenterPage()),
                      );
                      _loadUnreadCount();
                    },
                  ),
                  if (_unreadNotifCount > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: AppColors.error,
                            shape: BoxShape.circle,
                          ),
                          constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                          child: Text(
                            _unreadNotifCount > 9 ? '9+' : '$_unreadNotifCount',
                          style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          body: TimelinePage(
            availableTags: _availableTags,
            onCreatePost: () async {
              final result = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => CreatePostPage(availableTags: _availableTags)),
              );
              if (result == true && context.mounted) {
                context.read<TimelineBloc>().add(const RefreshTimelineEvent());
              }
            },
            onPostTap: (postId) async {
              final state = context.read<TimelineBloc>().state;
              if (state is TimelineLoaded) {
                final post = state.posts.where((p) => p.id == postId).firstOrNull;
                if (post != null) {
                  final isAdmin = widget.services.authContext.hasRole('admin') ||
                      widget.services.authContext.hasRole('super_admin');
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PostDetailPage(
                        post: post,
                        isLiked: post.isLiked,
                        likeCount: post.likeCount,
                        isAdmin: isAdmin,
                      ),
                    ),
                  );
                  if (context.mounted) {
                    context.read<TimelineBloc>().add(const RefreshTimelineEvent());
                  }
                }
              }
            },
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () async {
              final result = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => CreatePostPage(availableTags: _availableTags)),
              );
              if (result == true && context.mounted) {
                context.read<TimelineBloc>().add(const RefreshTimelineEvent());
              }
            },
            backgroundColor: AppColors.primary,
            shape: const CircleBorder(),
            child: const Icon(Icons.add, color: Colors.white, size: 28),
          ),
        ),
      ),
    );
  }
}
