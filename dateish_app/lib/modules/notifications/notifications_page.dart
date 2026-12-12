import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/realtime/socket_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_date.dart';
import '../../core/utils/di.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/notification_model.dart';
import '../../data/repositories/friend_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../routes/app_routes.dart';
import 'notifications_controller.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = ensurePut<NotificationsController>(
      () => NotificationsController(
        Get.find<NotificationRepository>(),
        Get.find<SocketService>(),
        Get.find<FriendRepository>(),
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 6),
              child: Row(
                children: [
                  const Text(
                    'Notifications',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const Spacer(),
                  Obx(
                    () => TextButton(
                      onPressed: controller.unreadCount == 0
                          ? null
                          : controller.markAllRead,
                      child: const Text(
                        'Mark all read',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Obx(
              () => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'All',
                      selected: !controller.unreadOnly.value,
                      onTap: () => controller.unreadOnly.value = false,
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Unread',
                      badge: controller.unreadCount,
                      selected: controller.unreadOnly.value,
                      onTap: () => controller.unreadOnly.value = true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Obx(() {
                if (controller.loading.value) {
                  return const NotificationsSkeleton();
                }
                if (controller.error.value.isNotEmpty &&
                    controller.notifications.isEmpty) {
                  return ErrorState(
                    message: controller.error.value,
                    onRetry: controller.fetch,
                  );
                }
                final items = controller.visible;
                if (items.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () => controller.fetch(silent: true),
                    color: AppColors.accent,
                    child: ListView(
                      children: const [
                        SizedBox(height: 90),
                        EmptyState(
                          icon: Icons.favorite_border,
                          title: 'Nothing here yet',
                          description:
                              'Likes, profile views and DP likes show up here.',
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => controller.fetch(silent: true),
                  color: AppColors.accent,
                  child: ListView.separated(
                    padding: const EdgeInsets.only(bottom: 20),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      thickness: 1,
                      color: AppColors.border(0.05),
                      indent: 76,
                    ),
                    itemBuilder: (_, index) {
                      final notification = items[index];
                      return _NotificationTile(
                        notification: notification,
                        busy: controller.respondingId.value == notification.id,
                        onAccept: () => controller.respondToFriendRequest(
                          notification,
                          'accept',
                        ),
                        onReject: () async {
                          final days = await _pickCooldown(context);
                          if (days == null) return;
                          await controller.respondToFriendRequest(
                            notification,
                            'reject',
                            cooldownDays: days,
                          );
                        },
                        onTap: () {
                          controller.markRead(notification);
                          if (notification.type == 'like' &&
                              notification.postId != null) {
                            Get.toNamed(
                              AppRoutes.postDetail,
                              arguments: {'postId': notification.postId},
                            );
                          } else {
                            Get.toNamed(
                              AppRoutes.userProfile,
                              arguments: {
                                'username': notification.username,
                                'source': 'notification',
                              },
                            );
                          }
                        },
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

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge = 0,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.border(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.border(0.2) : AppColors.border(0.08),
          ),
        ),
        child: Text(
          badge > 0 ? '$label ($badge)' : label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected
                ? Colors.white
                : Colors.white.withValues(alpha: 0.55),
          ),
        ),
      ),
    );
  }
}

Future<int?> _pickCooldown(BuildContext context) {
  var days = 7;
  const options = [1, 3, 7, 14, 30];

  return showModalBottomSheet<int>(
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
                children: options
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
                              color: days == option ? Colors.black : Colors.white70,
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
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.onTap,
    this.onAccept,
    this.onReject,
    this.busy = false,
  });

  final AppNotification notification;
  final VoidCallback onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;

  /// This row's accept / reject call is in flight.
  final bool busy;

  IconData get _icon {
    switch (notification.type) {
      case 'like':
        return Icons.favorite;
      case 'dp_like':
        return Icons.camera_alt;
      case 'profile_view':
        return Icons.visibility;
      case 'friend_request':
      case 'friend_accepted':
        return Icons.person_add_alt_1;
      case 'friend_rejected':
        return Icons.person_off_outlined;
      default:
        return Icons.notifications;
    }
  }

  Color get _iconColor {
    switch (notification.type) {
      case 'like':
        return AppColors.accent;
      case 'dp_like':
        return AppColors.pink;
      case 'profile_view':
        return const Color(0xFF38BDF8);
      case 'friend_request':
      case 'friend_accepted':
        return AppColors.pink;
      case 'friend_rejected':
        return Colors.white70;
      default:
        return Colors.white70;
    }
  }

  @override
  Widget build(BuildContext context) {
    final unread = !notification.isRead;

    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: unread ? AppColors.pink.withValues(alpha: 0.14) : null,
          border: unread
              ? const Border(left: BorderSide(color: AppColors.pink, width: 3))
              : null,
        ),
        padding: EdgeInsets.fromLTRB(unread ? 13 : 16, 11, 16, 11),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Avatar(
                  imageUrl: notification.image,
                  size: 42,
                  name: notification.fullName.isEmpty
                      ? notification.username
                      : notification.fullName,
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 17,
                    height: 17,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(2.5),
                    child: FittedBox(child: Icon(_icon, color: _iconColor)),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: notification.username,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    TextSpan(
                      text: ' ${notification.actionText}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  AppDate.notificationTime(notification.createdAt),
                  style: TextStyle(
                    fontSize: 9.5,
                    color: Colors.white.withValues(alpha: 0.35),
                  ),
                ),
                if (unread) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: AppColors.pink,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
            if (notification.isFriendRequest && onAccept != null && busy) ...[
              const SizedBox(width: 12),
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(Colors.white70),
                ),
              ),
            ] else if (notification.isFriendRequest && onAccept != null) ...[
              const SizedBox(width: 8),
              Column(
                children: [
                  GestureDetector(
                    onTap: onAccept,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Accept',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  GestureDetector(
                    onTap: onReject,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.border(0.08),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Reject',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
