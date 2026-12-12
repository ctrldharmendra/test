import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/app_config.dart';
import '../network/api_client.dart';
import '../notifications/local_notifications.dart';
import '../utils/app_toast.dart';

/// Wraps the socket.io connection served by `server.js` (path /api/socket_io).
///
/// Mirrors the web `SocketInitializer`:
///  * registers the user id on every (re)connect so `user:<id>` rooms work,
///  * keeps the online user list in sync from `online-users:snapshot` and
///    `user:status-changed`,
///  * tracks the authoritative unread count from `unread:count-updated`,
///  * acknowledges delivery for incoming messages,
///  * raises a system notification (with sound) for messages that arrive while
///    the app is backgrounded,
///  * re-broadcasts chat/feed/notification events to controllers through
///    per-event streams,
///  * queues chat messages sent while the socket is still connecting and
///    flushes them once it is registered, so a slow connect never loses a
///    message.
class SocketService extends GetxService {
  SocketService(this._api);

  final ApiClient _api;

  io.Socket? _socket;
  int? _userId;

  final RxBool connected = false.obs;
  final RxList<int> onlineUserIds = <int>[].obs;
  final RxInt unreadCount = 0.obs;
  final RxInt unseenNotifications = 0.obs;

  /// Conversation currently open on screen — used to suppress message toasts and
  /// to avoid counting unread for the active chat, like `window.activeConversationId`
  /// on the web.
  int? activeConversationId;

  final Map<String, StreamController<Map<String, dynamic>>> _controllers = {};
  final Map<String, StreamSubscription<dynamic>> _subscriptions = {};

  /// Chat payloads accepted while offline; flushed right after `register`.
  final List<Map<String, dynamic>> _outbox = [];

  static const List<String> forwardedEvents = <String>[
    'message:new',
    'message:edited',
    'message:deleted',
    'message:reacted',
    'message:delivered',
    'message:seen',
    'message:error',
    'typing:update',
    'conversation:reaction-updated',
    'post:like-updated',
    'notification:new',
    'friend:responded',
  ];

  /// Emitted locally when the app comes back to the foreground.
  static const String appResumedEvent = 'app:resumed';

  bool get isConnected => connected.value;

  /// Per-event broadcast stream for controllers.
  Stream<Map<String, dynamic>> on(String event) => _controller(event).stream;

  StreamController<Map<String, dynamic>> _controller(String event) {
    return _controllers.putIfAbsent(
      event,
      () => StreamController<Map<String, dynamic>>.broadcast(),
    );
  }

  Future<void> startSession(int userId) async {
    _userId = userId;
    if (_socket == null) {
      _create();
    } else if (_socket!.connected) {
      _socket!.emit('register', userId);
      _flushOutbox();
    } else {
      _socket!.connect();
    }
    await refreshUnreadCount();
    await refreshNotificationCount();
  }

  void _create() {
    final socket = io.io(
      AppConfig.baseUrl,
      io.OptionBuilder()
          .setPath(AppConfig.socketPath)
          // `server.js` hands every plain HTTP request to Next, so engine.io
          // polling never completes there; the websocket transport is the only
          // one that works, on the web client too.
          .setTransports(['websocket'])
          .enableReconnection()
          .setReconnectionAttempts(20)
          .setReconnectionDelay(1500)
          .disableAutoConnect()
          .build(),
    );

    socket.onConnect((_) {
      connected.value = true;
      final userId = _userId;
      if (userId != null) {
        socket.emit('register', userId);
      }
      _flushOutbox();
      refreshUnreadCount();
      refreshNotificationCount();
    });

    socket.onDisconnect((_) {
      connected.value = false;
    });

    socket.onConnectError((data) {
      connected.value = false;
      debugPrint('[socket] connect_error $data');
    });

    socket.onError((data) => debugPrint('[socket] error $data'));

    socket.on('online-users:snapshot', (data) {
      if (data is List) {
        final ids = data
            .map((id) => int.tryParse('$id'))
            .whereType<int>()
            .toList(growable: false);
        onlineUserIds.assignAll(ids);
      }
    });

    socket.on('user:status-changed', (data) {
      if (data is! Map) return;
      final map = Map<String, dynamic>.from(data);
      final userId = int.tryParse('${map['userId']}');
      if (userId == null) return;
      final isOnline = map['isOnline'] == true;
      if (isOnline) {
        if (!onlineUserIds.contains(userId)) onlineUserIds.add(userId);
      } else {
        onlineUserIds.remove(userId);
      }
      // Chat list and chat header use this to pick up a fresh last seen.
      _controller('user:status-changed').add(map);
    });

    socket.on('unread:count-updated', (data) {
      if (data is Map && data['totalUnreadCount'] != null) {
        unreadCount.value = _asInt(data['totalUnreadCount']);
      }
    });

    socket.on('notification:new', (data) {
      if (data is! Map) return;
      final map = Map<String, dynamic>.from(data);
      if (map['unSeenNotificationCount'] != null) {
        unseenNotifications.value = _asInt(map['unSeenNotificationCount']);
      }
      _showNotificationToast(map);
      _showActivityNotification(map);
      _controller('notification:new').add(map);
    });

    socket.on('message:new', (data) {
      if (data is! Map) return;
      final map = Map<String, dynamic>.from(data);
      final senderId = _asInt(map['senderId']);
      final conversationId = _asInt(map['conversationId']);
      final isMine = senderId == _userId;

      if (!isMine) {
        // Tell the server this device received it (read receipts pipeline).
        socket.emit('message:ack-delivered', {
          'conversationId': conversationId,
          'messageId': map['id'],
        });

        if (activeConversationId != conversationId) {
          unreadCount.value = unreadCount.value + 1;
          final preview = map['type'] == 'image'
              ? '📷 Sent an image'
              : '${map['content'] ?? ''}';
          final sender = _senderLabel(map);
          AppToast.info(
            title: sender.isEmpty ? 'New message' : sender,
            message: preview.isEmpty ? 'You received a message' : preview,
          );
          unawaited(_showMessageNotification(map, conversationId));
        }
      }

      _controller('message:new').add(map);
    });

    for (final event in forwardedEvents) {
      if (event == 'message:new' || event == 'notification:new') continue;
      socket.on(event, (data) {
        if (data is Map) {
          _controller(event).add(Map<String, dynamic>.from(data));
        }
      });
    }

    _socket = socket;
    socket.connect();
  }

  void _flushOutbox() {
    final socket = _socket;
    if (socket == null || !socket.connected || _outbox.isEmpty) return;
    final pending = [..._outbox];
    _outbox.clear();
    for (final payload in pending) {
      socket.emit('message:send', payload);
    }
  }

  /// Queues a chat message until the socket is registered, mirroring what the
  /// optimistic bubble has already shown to the user.
  void sendChatMessage(Map<String, dynamic> payload) {
    final socket = _socket;
    if (socket != null && socket.connected) {
      socket.emit('message:send', payload);
      return;
    }

    _outbox.add(payload);
    if (socket == null) {
      if (_userId != null) _create();
    } else {
      socket.connect();
    }
  }

  bool get _isForeground {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  /// Raised for every message that is not in the open chat, foreground or not:
  /// a heads-up notification is harder to miss than an in-app toast.
  Future<void> _showMessageNotification(
    Map<String, dynamic> message,
    int conversationId,
  ) async {
    final body = message['type'] == 'image'
        ? '📷 Sent you a photo'
        : '${message['content'] ?? ''}';
    var userId = _asInt(message['senderId']);
    var username = '${message['senderUsername'] ?? ''}'.trim();
    var fullName = '${message['senderName'] ?? ''}'.trim();
    var image = '${message['senderImage'] ?? ''}'.trim();

    // A server build that predates the sender fields leaves the notification
    // anonymous, so fall back to the conversation's other participant.
    if (username.isEmpty && fullName.isEmpty) {
      final peer = await _peerOf(conversationId);
      if (peer != null) {
        userId = peer.id;
        username = peer.username;
        fullName = peer.fullName;
        if (image.isEmpty) image = peer.image;
      }
    }

    await LocalNotifications.showMessage(
      conversationId: conversationId,
      title: fullName.isNotEmpty
          ? fullName
          : (username.isNotEmpty ? username : 'New message'),
      body: body.isEmpty ? 'You received a message' : body,
      payload: {
        'kind': 'chat',
        'conversationId': conversationId,
        'userId': userId,
        'username': username,
        'fullName': fullName,
        'image': image,
      },
    );
  }

  static String _senderLabel(Map<String, dynamic> message) {
    final name = '${message['senderName'] ?? ''}'.trim();
    if (name.isNotEmpty) return name;
    return '${message['senderUsername'] ?? ''}'.trim();
  }

  /// Looks up the peer of [conversationId] from the conversations endpoint.
  Future<({int id, String username, String fullName, String image})?> _peerOf(
    int conversationId,
  ) async {
    try {
      final data = await _api.get('/api/conversations');
      final list = data['conversations'];
      if (list is! List) return null;
      for (final item in list) {
        if (item is! Map) continue;
        if (_asInt(item['conversationId']) != conversationId) continue;
        final other = item['otherUser'];
        if (other is! Map) return null;
        return (
          id: _asInt(other['id']),
          username: '${other['username'] ?? ''}',
          fullName: '${other['fullName'] ?? ''}',
          image: '${other['image'] ?? ''}',
        );
      }
    } catch (_) {
      // Best effort only; the notification still opens the right chat.
    }
    return null;
  }

  void _showActivityNotification(Map<String, dynamic> data) {
    if (_isForeground) return;

    final actor = data['actor'];
    final username = actor is Map ? '${actor['username'] ?? ''}' : '';
    final actorName = username.isEmpty ? 'Someone' : username;

    String title;
    String body;
    switch ('${data['type']}') {
      case 'like':
        title = 'New like';
        body = '$actorName liked your post';
        break;
      case 'dp_like':
        title = 'New like';
        body = '$actorName liked your photo';
        break;
      case 'profile_view':
        title = 'Profile view';
        body = '$actorName viewed your profile';
        break;
      case 'dislike':
        return;
      default:
        title = 'New activity';
        body = '$actorName interacted with you';
        break;
    }

    LocalNotifications.showAlert(
      tag: 'notification',
      title: title,
      body: body,
      payload: username.isEmpty
          ? const {'kind': 'notifications'}
          : {'kind': 'profile', 'username': username},
    );
  }

  void _showNotificationToast(Map<String, dynamic> data) {
    final actor = data['actor'];
    final actorName = actor is Map
        ? '${actor['username'] ?? actor['fullname'] ?? 'Someone'}'
        : 'Someone';

    switch ('${data['type']}') {
      case 'like':
        AppToast.success('$actorName just liked your post');
        break;
      case 'dp_like':
        AppToast.success('$actorName just liked your DP');
        break;
      case 'profile_view':
        AppToast.success('$actorName just viewed your profile');
        break;
      default:
        break;
    }
  }

  Future<void> refreshUnreadCount() async {
    if (_userId == null) return;
    try {
      final data = await _api.get('/api/messages/unread-count');
      unreadCount.value = _asInt(data['totalUnreadCount']);
    } catch (_) {
      // Badge stays at its last value; never blocks the UI.
    }
  }

  Future<void> refreshNotificationCount() async {
    if (_userId == null) return;
    try {
      final data = await _api.get('/api/notifications/count');
      final raw = data['count'];
      var count = 0;
      if (raw is List && raw.isNotEmpty && raw.first is Map) {
        count = _asInt((raw.first as Map)['count']);
      } else if (raw is Map) {
        count = _asInt(raw['count']);
      }
      unseenNotifications.value = count;
    } catch (_) {
      // Badge keeps its last value.
    }
  }

  /// Called by the lifecycle observer when the app returns to the foreground:
  /// Android may have dropped the socket while it was paused.
  Future<void> onAppResumed() async {
    if (_userId == null) return;

    if (_socket == null) {
      _create();
    } else if (!_socket!.connected) {
      _socket!.connect();
    } else {
      _socket!.emit('register', _userId);
      _flushOutbox();
    }

    await refreshUnreadCount();
    await refreshNotificationCount();
    _controller(appResumedEvent).add(const {});
  }

  void emit(String event, [Object? data]) {
    _socket?.emit(event, data);
  }

  void joinConversation(int conversationId) {
    activeConversationId = conversationId;
    _socket?.emit('conversation:join', conversationId);
  }

  void leaveConversation(int conversationId) {
    if (activeConversationId == conversationId) {
      activeConversationId = null;
    }
    _socket?.emit('conversation:leave', conversationId);
  }

  Future<void> stop() async {
    _userId = null;
    connected.value = false;
    activeConversationId = null;
    onlineUserIds.clear();
    unreadCount.value = 0;
    unseenNotifications.value = 0;
    _outbox.clear();
    _socket?.dispose();
    _socket = null;
  }

  @override
  void onClose() {
    _socket?.dispose();
    _socket = null;
    for (final subscription in _subscriptions.values) {
      subscription.cancel();
    }
    for (final controller in _controllers.values) {
      controller.close();
    }
    super.onClose();
  }

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }
}
