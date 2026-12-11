import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../modules/auth/auth_controller.dart';
import '../../modules/news/news_badge_controller.dart';
import 'socket_service.dart';

/// Keeps the live connection healthy across Android's background pauses:
/// when the app comes back, the socket is reconnected/re-registered and the
/// unread + notification badges are refreshed, so nothing silently goes stale.
class AppLifecycleObserver extends GetxService with WidgetsBindingObserver {
  AppLifecycleObserver(this._socket);

  final SocketService _socket;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _socket.onAppResumed();
      // Touch the session so the 30-day refresh token keeps sliding forward;
      // an active user should never be signed out by a timeout.
      if (Get.isRegistered<AuthController>()) {
        Get.find<AuthController>().ensureSession();
      }
      // New stories may have been posted while the app was in the background.
      if (Get.isRegistered<NewsBadgeController>()) {
        Get.find<NewsBadgeController>().load();
      }
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }
}
