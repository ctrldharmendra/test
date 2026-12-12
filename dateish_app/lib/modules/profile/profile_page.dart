import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/realtime/socket_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/di.dart';
import '../../core/widgets/image_viewer.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/discover_repository.dart';
import '../../routes/app_routes.dart';
import '../auth/auth_controller.dart';
import 'profile_controller.dart';
import 'widgets/posts_grid.dart';
import 'widgets/profile_header.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final ProfileController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ensurePut<ProfileController>(
      () => ProfileController(
        Get.find<DiscoverRepository>(),
        Get.find<AuthController>(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Obx(() {
          if (_controller.loading.value && _controller.profile.value == null) {
            return const ProfileSkeleton();
          }
          if (_controller.profile.value == null) {
            return ErrorState(
              message: _controller.error.value.isEmpty
                  ? 'Profile unavailable'
                  : _controller.error.value,
              onRetry: _controller.refresh,
            );
          }

          final user = _controller.profile.value!;
          // The profile endpoint has no live status, so read the socket's
          // online list too — that is what tells you *yourself* are online.
          final online =
              Get.find<SocketService>().onlineUserIds.contains(user.id) ||
              user.isOnline;

          return RefreshIndicator(
            onRefresh: _controller.refresh,
            color: AppColors.accent,
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.metrics.extentAfter < 400) {
                  _controller.loadMore();
                }
                return false;
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 10, 10, 0),
                          child: Row(
                            children: [
                              const Text(
                                'Profile',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                onPressed: () =>
                                    Get.toNamed(AppRoutes.settings),
                                icon: const Icon(
                                  Icons.settings_outlined,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ProfileHeader(
                          user: user,
                          online: online,
                          postCount: _controller.count.value,
                          showEmail: true,
                          showLastSeen: false,
                          onTapAvatar: () => Get.to(
                            () => ImageViewerPage(
                              imageUrl: user.image,
                              username: user.username,
                              avatarUrl: user.image,
                              likeCount: user.dpLikeCount,
                              liked: user.dpLikedByMe,
                              showLike: false,
                            ),
                          ),
                          // Liking your own DP is rejected by the backend.
                          onToggleLike: null,
                          actions: [
                            Expanded(
                              child: _Action(
                                icon: Icons.settings_outlined,
                                label: 'Settings',
                                onTap: () => Get.toNamed(AppRoutes.settings),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _Action(
                                icon: Icons.logout,
                                label: 'Logout',
                                color: AppColors.accent,
                                onTap: () => _confirmLogout(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  PostsGridSliver(posts: _controller.posts),
                  SliverToBoxAdapter(
                    child: Obx(
                      () => _controller.loadingMore.value
                          ? const Padding(
                              padding: EdgeInsets.symmetric(vertical: 20),
                              child: Center(
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox(height: 30),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Logout', style: TextStyle(fontSize: 15)),
        content: const Text(
          'Are you sure you want to logout?',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Logout',
              style: TextStyle(color: AppColors.accent),
            ),
          ),
        ],
      ),
    );

    if (result == true) {
      Get.find<SocketService>().leaveConversation(
        Get.find<SocketService>().activeConversationId ?? 0,
      );
      await Get.find<AuthController>().logout();
    }
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = Colors.white,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border(0.07)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
