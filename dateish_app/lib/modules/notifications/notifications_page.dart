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

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  IconData get _icon {
    switch (notification.type) {
      case 'like':
        return Icons.favorite;
      case 'dp_like':
        return Icons.camera_alt;
      case 'profile_view':
        return Icons.visibility;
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
          ],
        ),
      ),
    );
  }
}
