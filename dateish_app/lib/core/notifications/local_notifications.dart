import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

import '../../modules/auth/auth_controller.dart';
import '../../routes/app_routes.dart';

/// System notifications (with sound) for messages and activity that arrive
/// while the app is not in the foreground.
///
/// The backend only speaks Socket.IO, so these are raised from the live socket
/// events while the process is alive; they are not push notifications once
/// Android kills the app.
class LocalNotifications {
  LocalNotifications._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;
  static Map<String, dynamic>? _pendingPayload;

  static bool get isReady => _initialized;

  // Channel ids are versioned because Android freezes a channel's importance,
  // sound and vibration the first time it is created: bumping the id is the
  // only way an existing install picks up new settings (for example a build
  // that made the channel silent).
  static const String _messagesChannel = 'dateish_messages_v2';
  static const String _alertsChannel = 'dateish_alerts_v2';

  static AndroidNotificationDetails _messageDetails(String body) =>
      AndroidNotificationDetails(
        _messagesChannel,
        'Messages',
        channelDescription: 'New chat messages',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        enableLights: true,
        category: AndroidNotificationCategory.message,
        ticker: 'New message',
        styleInformation: BigTextStyleInformation(body),
      );

  static AndroidNotificationDetails _alertDetails(String body) =>
      AndroidNotificationDetails(
        _alertsChannel,
        'Activity',
        channelDescription: 'Likes, profile views and other activity',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        enableLights: true,
        category: AndroidNotificationCategory.social,
        ticker: 'New activity',
        styleInformation: BigTextStyleInformation(body),
      );

  static Future<void> init() async {
    if (_initialized) return;
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );

      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (response) =>
            _handlePayload(response.payload),
      );

      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        _pendingPayload = _decode(launch?.notificationResponse?.payload);
      }

      _initialized = true;
    } catch (error) {
      debugPrint('[notifications] init failed: $error');
    }
  }

  /// Android 13+ needs runtime consent before anything can be shown.
  static Future<void> requestPermission() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestNotificationsPermission();
    } catch (_) {
      // Permission API is unavailable on older Android versions.
    }
  }

  static Future<void> showMessage({
    required int conversationId,
    required String title,
    required String body,
    required Map<String, dynamic> payload,
  }) {
    return _show(
      id: conversationId,
      title: title,
      body: body,
      details: _messageDetails(body),
      payload: payload,
    );
  }

  static Future<void> showAlert({
    required String tag,
    required String title,
    required String body,
    required Map<String, dynamic> payload,
  }) {
    return _show(
      id: tag.hashCode & 0x7fffffff,
      title: title,
      body: body,
      details: _alertDetails(body),
      payload: payload,
    );
  }

  static Future<void> _show({
    required int id,
    required String title,
    required String body,
    required AndroidNotificationDetails details,
    required Map<String, dynamic> payload,
  }) async {
    if (!_initialized) return;
    try {
      await _plugin.show(
        id,
        title,
        body,
        NotificationDetails(android: details),
        payload: jsonEncode(payload),
      );
    } catch (error) {
      debugPrint('[notifications] show failed: $error');
    }
  }

  /// Opens whatever the tapped notification pointed at. Called again from the
  /// splash screen for a cold start that came from a notification.
  static void flushPending() {
    final payload = _pendingPayload;
    _pendingPayload = null;
    if (payload != null) _navigate(payload);
  }

  static Map<String, dynamic>? _decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // Ignore malformed payloads.
    }
    return null;
  }

  static void _handlePayload(String? raw) {
    final payload = _decode(raw);
    if (payload == null) return;
    _navigate(payload);
  }

  static void _navigate(Map<String, dynamic> payload) {
    if (!Get.isRegistered<AuthController>() ||
        !Get.find<AuthController>().isLoggedIn) {
      _pendingPayload = payload;
      return;
    }

    switch ('${payload['kind']}') {
      case 'chat':
        final conversationId = _int(payload['conversationId']);
        final userId = _int(payload['userId']);
        if (conversationId == 0) return;
        if (userId == 0) {
          // Older server payloads carry no sender details: land on the list.
          Get.toNamed(AppRoutes.chats);
          return;
        }
        Get.toNamed(
          AppRoutes.chatRoom,
          arguments: {
            'conversationId': conversationId,
            'userId': userId,
            'username': '${payload['username'] ?? ''}',
            'fullName': '${payload['fullName'] ?? ''}',
            'image': '${payload['image'] ?? ''}',
          },
        );
        break;
      case 'notifications':
        Get.toNamed(AppRoutes.notifications);
        break;
      case 'profile':
        final username = '${payload['username'] ?? ''}';
        if (username.isEmpty) return;
        Get.toNamed(
          AppRoutes.userProfile,
          arguments: {'username': username, 'source': 'notification'},
        );
        break;
      default:
        break;
    }
  }

  static int _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }
}
