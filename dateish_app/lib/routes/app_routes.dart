/// Central route table. Names mirror the web routes.
class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String googleComplete = '/signup/google';

  static const String home = '/home';
  static const String explore = '/explore';
  static const String feed = '/feed';
  static const String search = '/search';
  static const String createPost = '/create-post';
  static const String postDetail = '/post-detail';

  static const String chats = '/chats';
  static const String chatRoom = '/chats/room';

  static const String news = '/news';
  static const String notifications = '/notifications';
  static const String profile = '/profile';
  static const String userProfile = '/user';
  static const String settings = '/settings';
  static const String editProfile = '/profile/edit';
}

/// Index of each tab inside the home shell.
class HomeTabs {
  HomeTabs._();

  static const int explore = 0;
  static const int feed = 1;
  static const int search = 2;
  static const int chats = 3;
  static const int notifications = 4;
  static const int profile = 5;
}
