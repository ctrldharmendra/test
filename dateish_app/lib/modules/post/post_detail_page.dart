import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/network/api_client.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_date.dart';
import '../../core/utils/di.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/image_viewer.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/feed_repository.dart';
import '../../routes/app_routes.dart';
import 'post_detail_controller.dart';

class PostDetailPage extends StatelessWidget {
  const PostDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    final postId = Get.arguments is Map
        ? (Get.arguments['postId'] as num?)?.toInt() ?? 0
        : 0;
    final controller = ensurePut<PostDetailController>(
      () => PostDetailController(
        Get.find<FeedRepository>(),
        Get.find<SocketService>(),
        postId,
      ),
      tag: 'post-$postId',
    );

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: Get.back,
        ),
        title: const Text(
          'Post',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      body: Obx(() {
        if (controller.loading.value) {
          return const PostDetailSkeleton();
        }
        if (controller.error.value.isNotEmpty || controller.post.value == null) {
          return ErrorState(
            message: controller.error.value.isEmpty
                ? 'Post not found'
                : controller.error.value,
            onRetry: controller.fetch,
          );
        }

        final post = controller.post.value!;
        final image = ApiClient.resolveMediaUrl(post.imageUrl);

        return ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            GestureDetector(
              onTap: image.isEmpty
                  ? null
                  : () => Get.to(
                        () => ImageViewerPage(
                          imageUrl: post.imageUrl,
                          username: post.user.username,
                          avatarUrl: post.user.image,
                          caption: post.caption,
                          showLike: false,
                        ),
                      ),
              child: Container(
                color: AppColors.card,
                constraints: const BoxConstraints(maxHeight: 460),
                child: image.isEmpty
                    ? const SizedBox(
                        height: 120,
                        child: Center(
                          child: Icon(Icons.image_not_supported_outlined),
                        ),
                      )
                    : CachedNetworkImage(
                        imageUrl: image,
                        fit: BoxFit.contain,
                        width: double.infinity,
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Get.toNamed(
                      AppRoutes.userProfile,
                      arguments: {
                        'username': post.user.username,
                        'source': 'post',
                      },
                    ),
                    child: Row(
                      children: [
                        Avatar(
                          imageUrl: post.user.image,
                          size: 38,
                          name: post.user.fullName,
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              post.user.fullName.isEmpty
                                  ? post.user.username
                                  : post.user.fullName,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '@${post.user.username}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF9A9A9A),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    AppDate.relativePostDate(post.createdAt),
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.white.withValues(alpha: 0.4),
                    ),
                  ),
                ],
              ),
            ),
            if ((post.caption ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Text(
                  post.caption!,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: controller.toggleLike,
                    child: Row(
                      children: [
                        Icon(
                          post.likedByMe
                              ? Icons.favorite
                              : Icons.favorite_border,
                          size: 24,
                          color: post.likedByMe
                              ? AppColors.accent
                              : Colors.white70,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${post.likeCount}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (controller.likers.isNotEmpty) ...[
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'LIKED BY',
                  style: TextStyle(
                    fontSize: 9,
                    letterSpacing: 1.2,
                    color: Colors.white.withValues(alpha: 0.35),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 62,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: controller.likers.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, index) {
                    final liker = controller.likers[index];
                    return GestureDetector(
                      onTap: () => Get.toNamed(
                        AppRoutes.userProfile,
                        arguments: {
                          'username': liker.username,
                          'source': 'likers',
                        },
                      ),
                      child: SizedBox(
                        width: 48,
                        child: Column(
                          children: [
                            Avatar(
                              imageUrl: liker.image,
                              size: 38,
                              name: liker.username,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              liker.username,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                color: Colors.white.withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        );
      }),
    );
  }
}
