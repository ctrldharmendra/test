import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/di.dart';
import '../../core/widgets/image_viewer.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/discover_repository.dart';
import 'user_profile_controller.dart';
import 'widgets/posts_grid.dart';
import 'widgets/profile_header.dart';

class UserProfilePage extends StatelessWidget {
  const UserProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final args = Get.arguments is Map ? Get.arguments as Map : const {};
    final username = '${args['username'] ?? ''}';
    final source = '${args['source'] ?? 'explore'}';

    final controller = ensurePut<UserProfileController>(
      () => UserProfileController(
        Get.find<DiscoverRepository>(),
        Get.find<ChatRepository>(),
        username,
        source,
      ),
      tag: 'user-$username',
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: Get.back,
        ),
        title: Text(
          '@$username',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      body: Obx(() {
        if (controller.loading.value && controller.profile.value == null) {
          return const UserProfileSkeleton();
        }
        if (controller.profile.value == null) {
          return ErrorState(
            message: controller.error.value.isEmpty
                ? 'Profile unavailable'
                : controller.error.value,
            onRetry: controller.refresh,
          );
        }

        final user = controller.profile.value!;

        return RefreshIndicator(
          onRefresh: controller.refresh,
          color: AppColors.accent,
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.metrics.extentAfter < 400) {
                controller.loadMore();
              }
              return false;
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: ProfileHeader(
                    user: user,
                    postCount: controller.count.value,
                    onTapAvatar: () => Get.to(
                      () => ImageViewerPage(
                        imageUrl: user.image,
                        username: user.username,
                        avatarUrl: user.image,
                        likeCount: user.dpLikeCount,
                        liked: user.dpLikedByMe,
                        onToggleLike: () async {
                          await controller.toggleDpLike();
                          final current = controller.profile.value;
                          if (current == null) return null;
                          return (
                            liked: current.dpLikedByMe,
                            likeCount: current.dpLikeCount,
                          );
                        },
                      ),
                    ),
                    onToggleLike: controller.toggleDpLike,
                    actions: [
                      Expanded(
                        child: Obx(
                          () => GestureDetector(
                            onTap: controller.openingChat.value
                                ? null
                                : controller.messageUser,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                gradient: AppColors.primaryButton,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (controller.openingChat.value)
                                    const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation(
                                          Colors.white,
                                        ),
                                      ),
                                    )
                                  else
                                    const Icon(
                                      Icons.chat_bubble_outline,
                                      size: 15,
                                    ),
                                  const SizedBox(width: 7),
                                  const Text(
                                    'Message',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                PostsGridSliver(posts: controller.posts),
                const SliverToBoxAdapter(child: SizedBox(height: 30)),
              ],
            ),
          ),
        );
      }),
    );
  }
}
