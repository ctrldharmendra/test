import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/realtime/socket_service.dart';
import '../../data/repositories/discover_repository.dart';
import '../../data/repositories/feed_repository.dart';
import '../../data/repositories/friend_repository.dart';
import '../../data/repositories/news_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/di.dart';
import '../../core/widgets/avatar.dart';
import '../../routes/app_routes.dart';
import '../auth/auth_controller.dart';
import '../../data/repositories/chat_repository.dart';
import '../chats/chats_controller.dart';
import '../chats/chats_page.dart';
import '../explore/explore_page.dart';
import '../feed/feed_controller.dart';
import '../feed/feed_page.dart';
import '../news/news_badge_controller.dart';
import '../notifications/notifications_controller.dart';
import '../notifications/notifications_page.dart';
import '../post/create_post_page.dart';
import '../profile/profile_controller.dart';
import '../profile/profile_page.dart';
import '../search/search_page.dart';

/// Bottom-navigation shell that hosts the six destinations of the web's
/// BottomNav (home, feed, search, chats, notifications, profile) plus the
/// elevated "Post" action in the middle.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialTab = HomeTabs.explore});

  final int initialTab;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _index = widget.initialTab.clamp(0, 5);

  @override
  void initState() {
    super.initState();
    // Feed + profile live for the whole session so the post flow can refresh
    // them and the tabs keep their scroll/state.
    ensurePut<FeedController>(
      () =>
          FeedController(Get.find<FeedRepository>(), Get.find<SocketService>()),
    );
    ensurePut<ProfileController>(
      () => ProfileController(
        Get.find<DiscoverRepository>(),
        Get.find<AuthController>(),
      ),
    );
    // Refresh the unseen news badge whenever the shell is (re)built, e.g. right
    // after a login.
    ensurePut<NewsBadgeController>(
      () => NewsBadgeController(Get.find<NewsRepository>()),
    ).load();
    if (!Get.isRegistered<ChatsController>()) {
      Get.put(
        ChatsController(
          Get.find<ChatRepository>(),
          Get.find<SocketService>(),
          Get.find<AuthController>(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _index,
        children: const [
          ExplorePage(),
          FeedPage(),
          SearchPage(),
          ChatsPage(),
          NotificationsPage(),
          ProfilePage(),
        ],
      ),
      bottomNavigationBar: _BottomNav(
        index: _index,
        onSelect: _select,
        onPost: () async {
          HapticFeedback.selectionClick();
          final created = await Get.to(() => const CreatePostPage());
          if (created == true) {
            // Show the post straight away: jump to the feed and reload it.
            setState(() => _index = HomeTabs.feed);
            Get.find<FeedController>().fetch(silent: true);
            Get.find<ProfileController>().refresh();
          }
        },
      ),
    );
  }

  void _select(int index) {
    setState(() => _index = index);
    if (index == HomeTabs.notifications) {
      // Reading the alerts tab clears the badge, even if no alert was opened.
      ensurePut<NotificationsController>(
        () => NotificationsController(
          Get.find<NotificationRepository>(),
          Get.find<SocketService>(),
          Get.find<FriendRepository>(),
        ),
      );
      Get.find<NotificationsController>().markAllSeen();
      Get.find<NotificationsController>().fetch(silent: true);
    }
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.index,
    required this.onSelect,
    required this.onPost,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final Future<void> Function() onPost;

  @override
  Widget build(BuildContext context) {
    final socket = Get.find<SocketService>();
    final auth = Get.find<AuthController>();

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0B0B0B),
        border: Border(top: BorderSide(color: AppColors.border(0.08))),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              _item(
                icon: Icons.home_outlined,
                activeIcon: Icons.home,
                tab: HomeTabs.explore,
                label: 'Home',
              ),
              _item(
                icon: Icons.explore_outlined,
                activeIcon: Icons.explore,
                tab: HomeTabs.feed,
                label: 'Feed',
              ),
              _item(
                icon: Icons.search,
                activeIcon: Icons.search,
                tab: HomeTabs.search,
                label: 'Search',
              ),
              _postButton(),
              Obx(
                () => _item(
                  icon: Icons.chat_bubble_outline,
                  activeIcon: Icons.chat_bubble,
                  tab: HomeTabs.chats,
                  label: 'Chats',
                  badge: socket.unreadCount.value,
                ),
              ),
              Obx(
                () => _item(
                  icon: Icons.favorite_border,
                  activeIcon: Icons.favorite,
                  tab: HomeTabs.notifications,
                  label: 'Alerts',
                  badge: socket.unseenNotifications.value,
                ),
              ),
              Obx(
                () => _item(
                  icon: Icons.person_outline,
                  activeIcon: Icons.person,
                  tab: HomeTabs.profile,
                  label: 'Profile',
                  avatarPath: auth.user.value?.image,
                  isProfile: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _postButton() {
    return Expanded(
      child: GestureDetector(
        onTap: onPost,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: AppColors.primaryButton,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.pink.withValues(alpha: 0.35),
                  blurRadius: 14,
                ),
              ],
            ),
            child: const Icon(Icons.add, color: Colors.white, size: 24),
          ),
        ),
      ),
    );
  }

  Widget _item({
    required IconData icon,
    required IconData activeIcon,
    required int tab,
    required String label,
    int badge = 0,
    String? avatarPath,
    bool isProfile = false,
  }) {
    final selected = index == tab;
    final color = selected
        ? Colors.white
        : Colors.white.withValues(alpha: 0.45);

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onSelect(tab);
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                if (isProfile && (avatarPath ?? '').isNotEmpty)
                  SizedBox(
                    width: 21,
                    height: 21,
                    child: Avatar(
                      imageUrl: avatarPath,
                      size: 21,
                      online: false,
                    ),
                  )
                else
                  Icon(selected ? activeIcon : icon, size: 20, color: color),
                if (badge > 0)
                  Positioned(
                    right: -8,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      constraints: const BoxConstraints(minWidth: 15),
                      height: 15,
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        badge > 99 ? '99+' : '$badge',
                        style: const TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 8.5,
                color: color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
