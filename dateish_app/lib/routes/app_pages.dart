import 'package:get/get.dart';

import '../modules/auth/google_signup/google_complete_page.dart';
import '../modules/auth/login/login_page.dart';
import '../modules/auth/signup/signup_page.dart';
import '../modules/chats/chat_window_page.dart';
import '../modules/home/home_shell.dart';
import '../modules/news/news_page.dart';
import '../modules/onboarding/onboarding_page.dart';
import '../modules/notifications/notifications_page.dart';
import '../modules/post/create_post_page.dart';
import '../modules/post/post_detail_page.dart';
import '../modules/profile/edit_profile_page.dart';
import '../modules/profile/profile_page.dart';
import '../modules/profile/user_profile_page.dart';
import '../modules/search/search_page.dart';
import '../modules/settings/settings_page.dart';
import '../modules/splash/splash_page.dart';
import 'app_routes.dart';

class AppPages {
  AppPages._();

  static const String initialRoute = AppRoutes.splash;

  static final List<GetPage<dynamic>> routes = [
    GetPage(name: AppRoutes.splash, page: () => const SplashPage()),
    GetPage(
      name: AppRoutes.onboarding,
      page: () => const OnboardingPage(),
      transition: Transition.fadeIn,
      transitionDuration: const Duration(milliseconds: 320),
    ),
    GetPage(name: AppRoutes.login, page: () => const LoginPage()),
    GetPage(name: AppRoutes.signup, page: () => const SignupPage()),
    GetPage(
      name: AppRoutes.googleComplete,
      page: () => const GoogleCompletePage(),
    ),
    GetPage(name: AppRoutes.home, page: () => const HomeShell()),
    GetPage(name: AppRoutes.explore, page: () => const HomeShell()),
    GetPage(name: AppRoutes.feed, page: () => const HomeShell()),
    GetPage(name: AppRoutes.search, page: () => const SearchPage()),
    GetPage(name: AppRoutes.createPost, page: () => const CreatePostPage()),
    GetPage(name: AppRoutes.postDetail, page: () => const PostDetailPage()),
    GetPage(
      name: AppRoutes.chats,
      page: () => const HomeShell(initialTab: HomeTabs.chats),
    ),
    GetPage(name: AppRoutes.chatRoom, page: () => const ChatWindowPage()),
    GetPage(name: AppRoutes.news, page: () => const NewsPage()),
    GetPage(
      name: AppRoutes.notifications,
      page: () => const NotificationsPage(),
    ),
    GetPage(name: AppRoutes.profile, page: () => const ProfilePage()),
    GetPage(name: AppRoutes.userProfile, page: () => const UserProfilePage()),
    GetPage(name: AppRoutes.settings, page: () => const SettingsPage()),
    GetPage(name: AppRoutes.editProfile, page: () => const EditProfilePage()),
  ];
}
