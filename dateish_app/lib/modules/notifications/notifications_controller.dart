import 'dart:async';

import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/utils/app_toast.dart';
import '../../data/models/notification_model.dart';
import '../../data/repositories/friend_repository.dart';
import '../../data/repositories/notification_repository.dart';

class NotificationsController extends GetxController {
  NotificationsController(this._repo, this._socket, this._friends);

  final NotificationRepository _repo;
  final SocketService _socket;
  final FriendRepository _friends;

  final RxList<AppNotification> notifications = <AppNotification>[].obs;
  final RxBool loading = true.obs;
  final RxString error = ''.obs;
  final RxBool unreadOnly = false.obs;
  final RxBool responding = false.obs;

  StreamSubscription<Map<String, dynamic>>? _sub;
  StreamSubscription<Map<String, dynamic>>? _resumeSub;

  @override
  void onInit() {
    super.onInit();
    fetch();
    markAllSeen();

    _resumeSub = _socket.on(SocketService.appResumedEvent).listen((_) {
      fetch(silent: true);
    });

    _sub = _socket.on('notification:new').listen((event) {
      final actor = event['actor'];
      final actorId = actor is Map ? _int(actor['id']) : 0;
      final actorName = actor is Map
          ? '${actor['fullname'] ?? actor['username'] ?? 'Someone'}'
          : 'Someone';

      notifications.insert(
        0,
        AppNotification(
          id: _int(event['id']),
          actorId: actorId,
          type: '${event['type'] ?? ''}',
          postId: event['postId'] == null ? null : _int(event['postId']),
          isSeen: true,
          isRead: false,
          createdAt:
              '${event['createdAt'] ?? DateTime.now().toUtc().toIso8601String()}',
          userId: actorId,
          username: actor is Map ? '${actor['username'] ?? ''}' : '',
          fullName: actorName,
          image: actor is Map ? '${actor['dp'] ?? ''}' : '',
          friendshipId: event['friendshipId'] == null
              ? null
              : _int(event['friendshipId']),
          friendshipStatus: '${event['type']}' == 'friend_request'
              ? 'pending'
              : null,
          reRequestAfter: event['reRequestAfter'] == null
              ? null
              : '${event['reRequestAfter']}',
        ),
      );
      unreadOnly.value = unreadOnly.value;
    });
  }

  @override
  void onClose() {
    _sub?.cancel();
    _resumeSub?.cancel();
    super.onClose();
  }

  List<AppNotification> get visible => unreadOnly.value
      ? notifications.where((item) => !item.isRead).toList()
      : notifications;

  int get unreadCount => notifications.where((item) => !item.isRead).length;

  Future<void> fetch({bool silent = false}) async {
    if (!silent) loading.value = true;
    error.value = '';
    try {
      final list = await _repo.list();
      notifications.assignAll(list);
    } on ApiException catch (exception) {
      error.value = exception.message;
    } catch (_) {
      error.value = 'Failed to load notifications';
    } finally {
      loading.value = false;
    }
  }

  /// Clears the Alerts badge. Called whenever the alerts tab becomes visible
  /// (see `HomeShell`), so opening the tab always hides the red dot even if the
  /// notification was never opened one by one.
  Future<void> markAllSeen() async {
    _socket.unseenNotifications.value = 0;
    notifications.value = notifications
        .map((item) => item.copyWith(isSeen: true))
        .toList();
    try {
      await _repo.markAllSeen();
    } catch (_) {
      // Silent, like the web's best-effort call.
    }
  }

  Future<void> markRead(AppNotification notification) async {
    if (notification.isRead) return;
    final index = notifications.indexWhere(
      (item) => item.id == notification.id,
    );
    if (index != -1) {
      notifications[index] = notifications[index].copyWith(
        isRead: true,
        isSeen: true,
      );
    }
    try {
      await _repo.markRead(notification.id);
    } catch (_) {
      // Keep the optimistic state; the next refresh corrects it.
    }
  }

  Future<void> markAllRead() async {
    notifications.value = notifications
        .map((item) => item.copyWith(isRead: true))
        .toList();
    try {
      await _repo.markAllRead();
      AppToast.success('All notifications marked as read');
    } catch (_) {
      AppToast.error('Could not mark notifications as read');
    }
  }

  /// Accept / reject a friend request straight from the alerts list.
  Future<void> respondToFriendRequest(
    AppNotification notification,
    String action, {
    int cooldownDays = 7,
  }) async {
    final friendshipId = notification.friendshipId;
    if (friendshipId == null || responding.value) return;

    responding.value = true;
    try {
      final next = await _friends.respond(
        friendshipId: friendshipId,
        action: action,
        cooldownDays: cooldownDays,
      );

      final index = notifications.indexWhere(
        (item) => item.id == notification.id,
      );
      if (index != -1) {
        notifications[index] = notifications[index].copyWith(
          friendshipStatus: next.status,
          reRequestAfter: next.reRequestAfter,
          isRead: true,
          isSeen: true,
        );
      }

      if (action == 'accept') {
        AppToast.success('Friend request accepted');
      } else {
        AppToast.success(
          'Rejected. They can ask again in $cooldownDays day${cooldownDays == 1 ? '' : 's'}',
        );
      }
    } on ApiException catch (exception) {
      AppToast.error(exception.message);
    } catch (_) {
      AppToast.error('Could not respond to the request');
    } finally {
      responding.value = false;
    }
  }

  static int _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }
}
