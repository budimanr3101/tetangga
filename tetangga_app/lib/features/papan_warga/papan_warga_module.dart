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

/// Premium Beranda page with time-based greeting and refined AppBar.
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

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat pagi';
    if (hour < 15) return 'Selamat siang';
    if (hour < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  Widget _buildHeader(BuildContext context) {
    final tenantName = widget.services.tenantConfig.name;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.85),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.06),
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.3),
                width: 2,
              ),
            ),
            child: UserAvatar(
              imageUrl: _avatarUrl,
              name: _displayName,
              size: 38,
              fontSize: 15,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_getGreeting()}, $_displayName',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.3,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                Text(
                  tenantName,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textTertiary.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SearchPage(
                    availableTags: _availableTags,
                  ),
                ),
              );
            },
            child: Container(
              width: 40,
              height: 40,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
              child: const Icon(
                Icons.search_outlined,
                size: 20,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          GestureDetector(
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const NotificationCenterPage(),
                ),
              );
              _loadUnreadCount();
            },
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(
                    Icons.notifications_outlined,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                  if (_unreadNotifCount > 0)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.error,
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.error
                                  .withValues(alpha: 0.4),
                              blurRadius: 6,
                              spreadRadius: -1,
                            ),
                          ],
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 14,
                          minHeight: 14,
                        ),
                        child: Text(
                          _unreadNotifCount > 9
                              ? '9+'
                              : '$_unreadNotifCount',
                          style: const TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _timelineBloc,
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: AppColors.background,
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(72),
            child: SafeArea(
              top: true,
              bottom: false,
              child: _buildHeader(context),
            ),
          ),
          body: TimelinePage(
            availableTags: _availableTags,
            onCreatePost: () async {
              final result = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => CreatePostPage(
                    availableTags: _availableTags,
                  ),
                ),
              );
              if (result == true && context.mounted) {
                context.read<TimelineBloc>().add(
                  const RefreshTimelineEvent(),
                );
              }
            },
            onPostTap: (postId) async {
              final state = context.read<TimelineBloc>().state;
              if (state is TimelineLoaded) {
                final post = state.posts
                    .where((p) => p.id == postId)
                    .firstOrNull;
                if (post != null) {
                  final isAdmin = widget.services.authContext
                          .hasRole('admin') ||
                      widget.services.authContext
                          .hasRole('super_admin');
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
                    context.read<TimelineBloc>().add(
                      const RefreshTimelineEvent(),
                    );
                  }
                }
              }
            },
          ),
          floatingActionButton: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.35),
                  blurRadius: 20,
                  spreadRadius: -2,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  blurRadius: 8,
                  spreadRadius: 0,
                ),
              ],
            ),
            child: FloatingActionButton(
              onPressed: () async {
                final result = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => CreatePostPage(
                      availableTags: _availableTags,
                    ),
                  ),
                );
                if (result == true && context.mounted) {
                  context.read<TimelineBloc>().add(
                    const RefreshTimelineEvent(),
                  );
                }
              },
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              highlightElevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.add, size: 28),
            ),
          ),
        ),
      ),
    );
  }
}
