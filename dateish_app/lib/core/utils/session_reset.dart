import 'package:get/get.dart';

import '../../modules/chats/chats_controller.dart';
import '../../modules/explore/explore_controller.dart';
import '../../modules/feed/feed_controller.dart';
import '../../modules/news/news_badge_controller.dart';
import '../../modules/news/news_controller.dart';
import '../../modules/notifications/notifications_controller.dart';
import '../../modules/profile/profile_controller.dart';
import '../../modules/profile/user_profile_controller.dart';
import '../../modules/search/search_controller.dart';
import '../../modules/settings/settings_controller.dart';

/// Drops every controller that holds per-user data.
///
/// Without this a second login would reuse the previous account's feed, chats,
/// profile and search state.
void clearSessionControllers() {
  _drop<FeedController>();
  _drop<ChatsController>();
  _drop<ProfileController>();
  _drop<UserProfileController>();
  _drop<NotificationsController>();
  _drop<NewsController>();
  if (Get.isRegistered<NewsBadgeController>()) {
    Get.find<NewsBadgeController>().reset();
  }
  _drop<ExploreController>();
  _drop<PeopleSearchController>();
  _drop<SettingsController>();
}

void _drop<T>() {
  if (Get.isRegistered<T>()) {
    Get.delete<T>(force: true);
  }
}
