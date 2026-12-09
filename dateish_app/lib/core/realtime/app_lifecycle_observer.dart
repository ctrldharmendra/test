import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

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
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }
}
