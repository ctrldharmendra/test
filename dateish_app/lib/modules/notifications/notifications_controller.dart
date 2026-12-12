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

  /// Id of the alert currently being accepted / rejected (0 = none). Keeps the
  /// buttons of that one row disabled instead of locking the whole list.
  final RxInt respondingId = 0.obs;

  StreamSubscription<Map<String, dynamic>>? _sub;
  StreamSubscription<Map<String, dynamic>>? _respondedSub;
  StreamSubscription<Map<String, dynamic>>? _resumeSub;

  @override
  void onInit() {
    super.onInit();
    fetch();
    markAllSeen();

    _resumeSub = _socket.on(SocketService.appResumedEvent).listen((_) {
      fetch(silent: true);
    });

    // Answered here, on another device, or from the profile page: drop the
    // Accept / Reject buttons everywhere at once.
    _respondedSub = _socket.on('friend:responded').listen(_onFriendResponded);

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
    _respondedSub?.cancel();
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
    notifications.assignAll(
      notifications.map((item) => item.copyWith(isSeen: true)).toList(),
    );
    try {
      await _repo.markAllSeen();
    } catch (_) {
      // Silent, like the web's best-effort call.
    }
  }

  Future<void> markRead(AppNotification notification) async {
    if (notification.isRead) return;
    notifications.assignAll(
      notifications
          .map(
            (item) => item.id == notification.id
                ? item.copyWith(isRead: true, isSeen: true)
                : item,
          )
          .toList(),
    );
    try {
      await _repo.markRead(notification.id);
    } catch (_) {
      // Keep the optimistic state; the next refresh corrects it.
    }
  }

  Future<void> markAllRead() async {
    notifications.assignAll(
      notifications.map((item) => item.copyWith(isRead: true)).toList(),
    );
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
    if (friendshipId == null || respondingId.value != 0) return;

    respondingId.value = notification.id;
    try {
      final next = await _friends.respond(
        friendshipId: friendshipId,
        action: action,
        cooldownDays: cooldownDays,
      );

      _resolveFriendship(friendshipId, next.status, next.reRequestAfter);

      if (action == 'accept') {
        AppToast.success('Friend request accepted');
      } else {
        AppToast.success(
          'Rejected. They can ask again in $cooldownDays day${cooldownDays == 1 ? '' : 's'}',
        );
      }
    } on ApiException catch (exception) {
      // 409 means it was already answered somewhere else: take the server's
      // word for it instead of leaving stale buttons behind.
      if (exception.statusCode == 409) {
        await fetch(silent: true);
      }
      AppToast.error(exception.message);
    } catch (_) {
      await fetch(silent: true);
      AppToast.error('Could not respond to the request');
    } finally {
      respondingId.value = 0;
    }
  }

  /// Another device (or the profile page) answered a request.
  void _onFriendResponded(Map<String, dynamic> event) {
    final friendshipId = event['friendshipId'];
    final status = '${event['status'] ?? ''}';
    if (friendshipId == null || status.isEmpty) return;

    _resolveFriendship(
      _int(friendshipId),
      status,
      event['reRequestAfter'] == null ? null : '${event['reRequestAfter']}',
    );
  }

  /// Resolves every alert pointing at [friendshipId] — a re-sent request leaves
  /// older alerts for the same friendship behind, and all of them must lose the
  /// Accept / Reject buttons.
  void _resolveFriendship(
    int friendshipId,
    String status,
    String? reRequestAfter,
  ) {
    var changed = false;

    final next = notifications.map((item) {
      if (item.friendshipId != friendshipId || item.type != 'friend_request') {
        return item;
      }
      changed = true;
      return item.copyWith(
        friendshipStatus: status,
        reRequestAfter: reRequestAfter,
        isRead: true,
        isSeen: true,
      );
    }).toList();

    if (changed) notifications.assignAll(next);
  }

  static int _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }
}
