import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/network/api_client.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_date.dart';

import '../../core/utils/app_toast.dart';
import '../../core/utils/media_downloader.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/post_models.dart';
import '../../routes/app_routes.dart';
import '../news/widgets/news_shortcut_button.dart';
import 'feed_controller.dart';

class FeedPage extends StatefulWidget {
  const FeedPage({super.key});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  final FeedController _feed = Get.find<FeedController>();
  final SocketService _socket = Get.find<SocketService>();
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 320) {
      _feed.loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _FeedHeader(onOpenNews: () => Get.toNamed(AppRoutes.news)),
            Expanded(
              child: Obx(() {
                if (_feed.loading.value) {
                  return const FeedSkeleton();
                }
                if (_feed.error.value.isNotEmpty && _feed.posts.isEmpty) {
                  return ErrorState(
                    message: _feed.error.value,
                    onRetry: _feed.fetch,
                  );
                }
                if (_feed.posts.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () => _feed.fetch(silent: true),
                    color: AppColors.accent,
                    child: ListView(
                      children: const [
                        SizedBox(height: 120),
                        EmptyState(
                          icon: Icons.photo_camera_back_outlined,
                          title: 'No posts yet',
                          description: 'New posts will appear here.',
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => _feed.fetch(silent: true),
                  color: AppColors.accent,
                  child: ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: _feed.posts.length + 1,
                    itemBuilder: (context, index) {
                      if (index == _feed.posts.length) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          child: Center(
                            child: _feed.loadingMore.value
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    _feed.hasMore.value
                                        ? 'Scroll for more'
                                        : "You're all caught up",
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.white.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                          ),
                        );
                      }

                      final post = _feed.posts[index];
                      return PostCard(
                        post: post,
                        online:
                            _socket.onlineUserIds.contains(post.user.id) ||
                            post.isOnline,
                        onLike: () => _feed.toggleLike(post),
                        onOpenProfile: () => Get.toNamed(
                          AppRoutes.userProfile,
                          arguments: {
                            'username': post.user.username,
                            'source': 'feed',
                          },
                        ),
                        onOpenPost: () => Get.toNamed(
                          AppRoutes.postDetail,
                          arguments: {'postId': post.id},
                        ),
                      );
                    },
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

/// Feed app bar: logo + wordmark on the left, News shortcut on the right.
class _FeedHeader extends StatelessWidget {
  const _FeedHeader({required this.onOpenNews});

  final VoidCallback onOpenNews;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border(0.07))),
      ),
      child: Row(
        children: [
          Image.asset(
            'assets/dateishLogo.png',
            width: 26,
            height: 26,
            fit: BoxFit.contain,
          ),
          const SizedBox(width: 8),
          const Text(
            'Dateish',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const Spacer(),
          NewsShortcutButton(
            background: Colors.white.withValues(alpha: 0.08),
            onTap: onOpenNews,
          ),
        ],
      ),
    );
  }
}

/// Right-side menu of a feed post: download the photo into the gallery.
class _PostMenu extends StatefulWidget {
  const _PostMenu({required this.post});

  final Post post;

  @override
  State<_PostMenu> createState() => _PostMenuState();
}

class _PostMenuState extends State<_PostMenu> {
  bool _saving = false;

  Future<void> _download() async {
    if (_saving) return;
    setState(() => _saving = true);
    AppToast.info(
      title: 'Downloading',
      message: 'Saving this post to your gallery…',
    );
    try {
      await MediaDownloader.saveImage(widget.post.imageUrl ?? '');
      AppToast.success('Post saved to your gallery');
    } on MediaSaveException catch (error) {
      AppToast.error(error.message);
    } catch (_) {
      AppToast.error('Could not save the photo');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Post options',
      padding: EdgeInsets.zero,
      splashRadius: 18,
      color: AppColors.card,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppColors.border(0.1)),
      ),
      onSelected: (_) => _download(),
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          value: 'download',
          height: 42,
          child: Row(
            children: [
              if (_saving)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 1.8),
                )
              else
                Icon(
                  Icons.download_outlined,
                  size: 16,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              const SizedBox(width: 10),
              const Text('Download post', style: TextStyle(fontSize: 12.5)),
            ],
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(
          Icons.more_horiz,
          size: 16,
          color: Colors.white.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

/// One feed row, mirroring the web's FeedPost component.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.online,
    required this.onLike,
    required this.onOpenProfile,
    required this.onOpenPost,
  });

  final Post post;
  final bool online;
  final VoidCallback onLike;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenPost;

  @override
  Widget build(BuildContext context) {
    final image = ApiClient.resolveMediaUrl(post.imageUrl);

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border(0.22))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                GestureDetector(
                  onTap: onOpenProfile,
                  child: Row(
                    children: [
                      Avatar(
                        imageUrl: post.user.image,
                        size: 40,
                        name: post.user.fullName,
                        online: online,
                        showOnlineDot: true,
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            post.user.fullName.isEmpty
                                ? 'Unknown User'
                                : post.user.fullName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '@${post.user.username}',
                            style: const TextStyle(
                              color: Color(0xFFAFAFAF),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _PostMenu(post: post),
                    const SizedBox(height: 2),
                    Text(
                      AppDate.relativePostDate(post.createdAt).toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Image
          if (image.isNotEmpty)
            GestureDetector(
              onDoubleTap: onLike,
              onTap: onOpenPost,
              child: ClipRect(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 420),
                  child: CachedNetworkImage(
                    imageUrl: image,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (_, _) =>
                        Container(height: 260, color: AppColors.card),
                    errorWidget: (_, _, _) => Container(
                      height: 160,
                      color: AppColors.card,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // Actions
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                GestureDetector(
                  onTap: onLike,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    children: [
                      Icon(
                        post.likedByMe ? Icons.favorite : Icons.favorite_border,
                        size: 21,
                        color: post.likedByMe
                            ? AppColors.accent
                            : Colors.white.withValues(alpha: 0.6),
                      ),
                      if (post.likeCount > 0) ...[
                        const SizedBox(width: 7),
                        Text(
                          '${post.likeCount}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withValues(alpha: 0.45),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                GestureDetector(
                  onTap: () => AppToast.info(
                    title: 'Share',
                    message: 'Sharing is under development.',
                  ),
                  child: Icon(
                    Icons.ios_share,
                    size: 16,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
          // Caption
          if ((post.caption ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '${post.user.username} ',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextSpan(
                      text: post.caption,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Text(
              AppDate.relativePostDate(post.createdAt).toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                letterSpacing: 0.7,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
