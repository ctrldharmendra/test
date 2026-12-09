import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/post_models.dart';
import '../../../routes/app_routes.dart';

/// Sliver version of the web's PostsGrid (3 columns, square tiles).
class PostsGridSliver extends StatelessWidget {
  const PostsGridSliver({super.key, required this.posts});

  final List<Post> posts;

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 42),
          child: Column(
            children: [
              Icon(
                Icons.grid_on,
                size: 34,
                color: Colors.white.withValues(alpha: 0.2),
              ),
              const SizedBox(height: 10),
              Text(
                'No posts yet',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 2,
          crossAxisSpacing: 2,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final post = posts[index];
            final image = ApiClient.resolveMediaUrl(post.imageUrl);
            return GestureDetector(
              onTap: () => Get.toNamed(
                AppRoutes.postDetail,
                arguments: {'postId': post.id},
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(color: AppColors.card),
                  if (image.isNotEmpty)
                    CachedNetworkImage(
                      imageUrl: image,
                      fit: BoxFit.cover,
                      placeholder: (_, _) =>
                          Container(color: AppColors.card),
                      errorWidget: (_, _, _) => Container(
                        color: AppColors.card,
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.broken_image_outlined,
                          size: 18,
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                    )
                  else
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Text(
                          post.caption ?? '',
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 9.5,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
          childCount: posts.length,
        ),
      ),
    );
  }
}
