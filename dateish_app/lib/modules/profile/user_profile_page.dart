import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/realtime/socket_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_date.dart';
import '../../core/utils/di.dart';
import '../../core/widgets/image_viewer.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/user_models.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/discover_repository.dart';
import '../../data/repositories/friend_repository.dart';
import '../auth/auth_controller.dart';
import 'user_profile_controller.dart';
import 'widgets/posts_grid.dart';
import 'widgets/profile_header.dart';

/// Same presets as the web reject picker.
const List<int> _cooldownOptions = [1, 3, 7, 14, 30];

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
        Get.find<FriendRepository>(),
        Get.find<SocketService>(),
        username,
        source,
        Get.find<AuthController>().userId ?? 0,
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
                        child: _FriendshipActions(
                          controller: controller,
                          user: user,
                        ),
                      ),
                    ],
                  ),
                ),
                if (controller.postsHidden.value)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(24, 26, 24, 0),
                      child: Column(
                        children: [
                          Icon(
                            Icons.lock_outline,
                            size: 26,
                            color: Colors.white38,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'This account is private',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Add them as a friend to see their posts.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white38,
                            ),
                          ),
                        ],
                      ),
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

/// The main button under a profile: message, request, accept/reject, or the
/// remaining wait after a rejection.
class _FriendshipActions extends StatelessWidget {
  const _FriendshipActions({required this.controller, required this.user});

  final UserProfileController controller;
  final ProfileUser user;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final friendship = controller.friendship.value;
      final openingChat = controller.openingChat.value;
      final friendBusy = controller.friendBusy.value;

      if (friendship.isAccepted || controller.myId == user.id) {
        return _ActionButton(
          label: openingChat ? 'Opening...' : 'Message',
          icon: Icons.chat_bubble_outline,
          primary: true,
          busy: openingChat,
          onTap: controller.messageUser,
        );
      }

      if (friendship.isPendingReceived) {
        return Row(
          children: [
            Expanded(
              child: _ActionButton(
                label: 'Accept',
                icon: Icons.check,
                primary: true,
                busy: friendBusy,
                onTap: () => controller.respondFriendRequest(action: 'accept'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ActionButton(
                label: 'Reject',
                icon: Icons.close,
                busy: friendBusy,
                onTap: () => _pickCooldownAndReject(context),
              ),
            ),
          ],
        );
      }

      // Public profiles accept direct messages, so the friendship history
      // (including a rejection) never blocks the Message button. Only the
      // target's own privacy decides that.
      if (!user.isPrivate) {
        return _ActionButton(
          label: openingChat ? 'Opening...' : 'Message',
          icon: Icons.chat_bubble_outline,
          primary: true,
          busy: openingChat,
          onTap: controller.messageUser,
        );
      }

      if (friendship.isPendingSent) {
        return _ActionButton(
          label: 'Requested · tap to cancel',
          icon: Icons.hourglass_empty,
          busy: friendBusy,
          onTap: controller.cancelFriendRequest,
        );
      }

      if (friendship.isRejected) {
        final date = AppDate.longDate(friendship.reRequestAfter);

        if (friendship.isLocked) {
          // The person who rejected sees what they chose; the requester sees the
          // date they may try again.
          final label = friendship.isRequester
              ? 'Request rejected · request again ${date.isEmpty ? 'later' : 'on $date'}'
              : 'You rejected this request · they can request again ${date.isEmpty ? 'later' : 'on $date'}';
          return _ActionButton(
            label: label,
            icon: Icons.lock_outline,
            disabled: true,
            onTap: null,
          );
        }

        return _ActionButton(
          label: friendship.isRequester
              ? 'Request friendship again'
              : 'Request friendship',
          icon: Icons.person_add_alt_1,
          primary: true,
          busy: friendBusy,
          onTap: controller.sendFriendRequest,
        );
      }

      // Private account, no relationship yet.
      return _ActionButton(
        label: friendBusy ? 'Sending...' : 'Request friendship',
        icon: Icons.person_add_alt_1,
        primary: true,
        busy: friendBusy,
        onTap: controller.sendFriendRequest,
      );
    });
  }

  Future<void> _pickCooldownAndReject(BuildContext context) async {
    var days = 7;

    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.menu,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Reject friend request',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'They cannot send a new request until the time you choose ends.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _cooldownOptions
                      .map(
                        (option) => GestureDetector(
                          onTap: () => setSheetState(() => days = option),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: days == option
                                  ? Colors.white
                                  : AppColors.border(0.08),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '$option day${option == 1 ? '' : 's'}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: days == option
                                    ? Colors.black
                                    : Colors.white70,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                    ),
                    onPressed: () => Navigator.pop(sheetContext, days),
                    child: Text(
                      'Reject · allow request after $days day${days == 1 ? '' : 's'}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (picked != null) {
      await controller.respondFriendRequest(
        action: 'reject',
        cooldownDays: picked,
      );
    }
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
    this.busy = false,
    this.disabled = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;
  final bool busy;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final background = disabled
        ? AppColors.border(0.06)
        : primary
            ? null
            : AppColors.border(0.08);

    return GestureDetector(
      onTap: busy || disabled ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          gradient: primary && !disabled ? AppColors.primaryButton : null,
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(Colors.white),
                ),
              )
            else
              Icon(
                icon,
                size: 15,
                color: disabled ? Colors.white38 : Colors.white,
              ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: disabled ? Colors.white38 : Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
