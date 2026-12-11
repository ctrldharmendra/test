import 'package:get/get.dart';

import 'core/network/api_client.dart';
import 'core/network/session_store.dart';
import 'core/preferences/app_preferences.dart';
import 'core/notifications/local_notifications.dart';
import 'core/realtime/app_lifecycle_observer.dart';
import 'core/realtime/socket_service.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/chat_repository.dart';
import 'data/repositories/discover_repository.dart';
import 'data/repositories/feed_repository.dart';
import 'data/repositories/friend_repository.dart';
import 'data/repositories/news_repository.dart';
import 'data/repositories/notification_repository.dart';
import 'modules/auth/auth_controller.dart';
import 'modules/news/news_badge_controller.dart';
import 'modules/auth/signup/signup_controller.dart';

/// Registers every repository and long-lived controller in GetX.
///
/// Kept out of `main()` so widget tests can boot the real dependency graph.
Future<void> bootstrapDependencies() async {
  await SessionStore.init();
  await Get.putAsync<AppPreferences>(() => AppPreferences().init());

  final api = Get.put(ApiClient());
  final socket = Get.put(SocketService(api));

  // Local (in-process) system notifications with sound for background events.
  await LocalNotifications.init();
  Get.put(AppLifecycleObserver(socket), permanent: true);

  Get.put(AuthRepository(api));
  Get.put(ChatRepository(api));
  Get.put(FeedRepository(api));
  Get.put(NewsRepository(api));
  Get.put(NewsBadgeController(Get.find<NewsRepository>()));
  Get.put(DiscoverRepository(api));
  Get.put(FriendRepository(api));
  Get.put(NotificationRepository(api));
  Get.put(SearchHistoryRepository(api));
  Get.put(SettingsRepository(api));
  Get.put(LocationRepository(api));

  Get.put(
    AuthController(
      Get.find<AuthRepository>(),
      socket,
      Get.find<NotificationRepository>(),
    ),
  );

  // Shared by the signup page and the Google profile-completion page.
  Get.put(
    SignupController(
      Get.find<AuthRepository>(),
      Get.find<LocationRepository>(),
    ),
    permanent: true,
  );
}
