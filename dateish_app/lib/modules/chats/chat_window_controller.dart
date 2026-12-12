import 'dart:async';

import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/network/api_exception.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/utils/app_toast.dart';
import '../../core/utils/image_compressor.dart';
import '../../core/widgets/app_busy.dart';
import '../../data/models/chat_models.dart';
import '../../data/models/json_utils.dart';
import '../../data/repositories/chat_repository.dart';
import '../auth/auth_controller.dart';

typedef ChatWindowArgs = ({
  int conversationId,
  int userId,
  String username,
  String fullName,
  String image,
  String? lastSeenAt,
});

class ChatWindowController extends GetxController {
  ChatWindowController(this._repo, this._socket, this._auth, this.args);

  final ChatRepository _repo;
  final SocketService _socket;
  final AuthController _auth;
  final ChatWindowArgs args;
  final ImagePicker _picker = ImagePicker();

  int get conversationId => args.conversationId;
  ChatUser get otherUser => ChatUser(
        id: args.userId,
        username: args.username,
        fullName: args.fullName,
        image: args.image,
        lastSeenAt: args.lastSeenAt,
      );
  int get myId => _auth.user.value?.id ?? 0;

  final RxList<Message> messages = <Message>[].obs;
  final RxString nextCursor = ''.obs;
  final RxBool hasMore = false.obs;
  final RxBool loading = true.obs;
  final RxBool loadingMore = false.obs;
  final RxBool sending = false.obs;
  final RxBool uploading = false.obs;
  final RxString error = ''.obs;
  final Rxn<Message> replyTo = Rxn<Message>();
  final RxBool otherTyping = false.obs;
  final RxBool otherOnline = false.obs;

  /// Last seen of the other person, matching the page's source of truth: the
  /// navigation args when they carry it, otherwise the conversations payload.
  final RxString otherLastSeenAt = ''.obs;

  /// Disappearing messages mode of this conversation (`off`/`5h`/`12h`/`24h`).
  final RxString disappearMode = 'off'.obs;

  final List<StreamSubscription<Map<String, dynamic>>> _subs = [];
  final Map<String, Timer> _sendTimers = {};
  Timer? _typingStopTimer;
  bool _didEmitTyping = false;

  @override
  void onInit() {
    super.onInit();
    _socket.joinConversation(conversationId);
    otherOnline.value = _socket.onlineUserIds.contains(args.userId);
    otherLastSeenAt.value = args.lastSeenAt ?? '';
    if (otherLastSeenAt.value.isEmpty && !otherOnline.value) {
      unawaited(_fillLastSeen());
    }

    _subs.add(_socket.on('message:new').listen(_onMessage));
    _subs.add(_socket.on('message:delivered').listen(_onDelivered));
    _subs.add(_socket.on('message:seen').listen(_onSeen));
    _subs.add(_socket.on('message:edited').listen(_onEdited));
    _subs.add(_socket.on('message:deleted').listen(_onDeleted));
    _subs.add(_socket.on('message:reacted').listen(_onReacted));
    _subs.add(_socket.on('user:status-changed').listen(_onPresenceChanged));
    _subs.add(_socket.on('typing:update').listen(_onTyping));
    _subs.add(_socket.on('message:error').listen(_onError));
    _subs.add(
      _socket.on('conversation:disappear-updated').listen(_onDisappearUpdated),
    );
    _subs.add(_socket.on(SocketService.appResumedEvent).listen((_) {
      refreshQuietly();
    }));

    load();
  }

  @override
  void onClose() {
    for (final timer in _sendTimers.values) {
      timer.cancel();
    }
    _typingStopTimer?.cancel();
    if (_didEmitTyping) {
      _socket.emit('typing:stop', {'conversationId': conversationId});
    }
    _socket.leaveConversation(conversationId);
    for (final sub in _subs) {
      sub.cancel();
    }
    super.onClose();
  }

  /// The other person went online or offline while this chat is open. Going
  /// offline is when their last seen becomes meaningful: the server writes the
  /// timestamp just before broadcasting, so re-reading it gives the fresh time.
  void _onPresenceChanged(Map<String, dynamic> event) {
    if (asInt(event['userId']) != args.userId) return;

    final online = event['isOnline'] == true;
    otherOnline.value = online;
    if (online) {
      otherLastSeenAt.value = '';
      return;
    }
    unawaited(_fillLastSeen());
  }

  /// Opens without a timestamp (from a notification, for example): look it up
  /// once. The backend withholds it unless both sides allow last seen, so a
  /// hidden value simply keeps the header at "Offline".
  Future<void> _fillLastSeen() async {
    try {
      final page = await _repo.conversations(limit: 50);
      for (final conversation in page.conversations) {
        if (conversation.conversationId != conversationId) continue;
        otherLastSeenAt.value = conversation.otherUser.lastSeenAt ?? '';
        return;
      }
    } catch (_) {
      // Presence is decoration; the chat still works without it.
    }
  }

  Future<void> load() async {
    loading.value = true;
    error.value = '';
    try {
      final page = await _repo.messages(conversationId);
      final sorted = [...page.messages]
        ..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
      messages.assignAll(sorted);
      nextCursor.value = page.nextCursor ?? '';
      hasMore.value = page.hasMore;
      disappearMode.value = page.disappearMode;
      _markRead();
    } on ApiException catch (exception) {
      error.value = exception.message;
    } catch (_) {
      error.value = 'Failed to load messages';
    } finally {
      loading.value = false;
    }
  }

  Future<void> loadMore() async {
    if (loadingMore.value || !hasMore.value || nextCursor.value.isEmpty) return;

    loadingMore.value = true;
    try {
      final page = await _repo.messages(conversationId, cursor: nextCursor.value);
      final older = [...page.messages]
        ..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
      final existing = messages.map((m) => m.id).whereType<int>().toSet();
      messages.insertAll(
        0,
        older.where((m) => m.id == null || !existing.contains(m.id)),
      );
      nextCursor.value = page.nextCursor ?? '';
      hasMore.value = page.hasMore;
    } catch (_) {
      AppToast.error('Could not load older messages');
    } finally {
      loadingMore.value = false;
    }
  }

  // ---------------------------------------------------------------- sending

  Future<void> sendText(String raw) async {
    final text = raw.trim();
    if (text.isEmpty) return;

    final tempId = 'tmp-${DateTime.now().microsecondsSinceEpoch}';
    final optimistic = Message(
      tempId: tempId,
      senderId: myId,
      type: 'text',
      content: text,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      status: 'sending',
      replyTo: _replyPreview(),
      isOptimistic: true,
    );
    messages.add(optimistic);

    _socket.sendChatMessage({
      'conversationId': conversationId,
      'type': 'text',
      'content': text,
      'replyToMessageId': replyTo.value?.id,
      'tempId': tempId,
    });
    _watchSend(tempId);

    replyTo.value = null;
    _stopTyping();
  }

  Future<void> sendImage() async {
    if (uploading.value) return;

    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 100,
      maxWidth: 2400,
      maxHeight: 2400,
    );
    if (picked == null) return;

    // Chat photos are stored as a WebP under 300 KB, so sending one stays fast
    // on mobile data.
    final compressed = await AppBusy.run(
      () => ImageCompressor.compress(picked.path),
      message: 'Optimizing photo…',
    );
    if (isClosed) return;

    uploading.value = true;
    try {
      final url = await _repo.uploadMessageImage(
        filePath: compressed?.path ?? picked.path,
        fileName: compressed?.fileName ?? picked.name,
        mimeType: compressed?.mimeType ?? picked.mimeType,
      );

      final tempId = 'tmp-${DateTime.now().microsecondsSinceEpoch}';
      messages.add(
        Message(
          tempId: tempId,
          senderId: myId,
          type: 'image',
          imageUrl: url,
          createdAt: DateTime.now().toUtc().toIso8601String(),
          status: 'sending',
          replyTo: _replyPreview(),
          isOptimistic: true,
        ),
      );

      _socket.sendChatMessage({
        'conversationId': conversationId,
        'type': 'image',
        'imageUrl': url,
        'replyToMessageId': replyTo.value?.id,
        'tempId': tempId,
      });
      _watchSend(tempId);

      replyTo.value = null;
    } on ApiException catch (exception) {
      AppToast.error(exception.message);
    } catch (_) {
      AppToast.error('Could not send the photo');
    } finally {
      uploading.value = false;
    }
  }

  ReplyPreview? _replyPreview() {
    final message = replyTo.value;
    if (message == null) return null;
    return ReplyPreview(
      id: message.id ?? 0,
      senderId: message.senderId,
      type: message.type,
      content: message.content,
      imageUrl: message.imageUrl,
      isDeleted: message.isDeleted,
    );
  }

  void setReplyTo(Message? message) => replyTo.value = message;

  // -------------------------------------------------------------- reactions

  void react(Message message, String emoji) {
    if (message.id == null) return;
    _socket.emit('message:react', {
      'messageId': message.id,
      'emoji': emoji,
    });
  }

  void editMessage(Message message, String content) {
    if (message.id == null || content.trim().isEmpty) return;
    _socket.emit('message:edit', {
      'messageId': message.id,
      'newContent': content.trim(),
    });
  }

  void deleteMessage(Message message) {
    if (message.id == null) return;
    _socket.emit('message:delete', {'messageId': message.id});
  }

  // ----------------------------------------------------------------- typing

  void onInputChanged(String value) {
    if (value.trim().isEmpty) {
      _stopTyping();
      return;
    }
    if (!_didEmitTyping) {
      _didEmitTyping = true;
      _socket.emit('typing:start', {'conversationId': conversationId});
    }
    _typingStopTimer?.cancel();
    _typingStopTimer = Timer(const Duration(milliseconds: 1600), _stopTyping);
  }

  void _stopTyping() {
    _typingStopTimer?.cancel();
    if (!_didEmitTyping) return;
    _didEmitTyping = false;
    _socket.emit('typing:stop', {'conversationId': conversationId});
  }

  // ------------------------------------------------------------------ reads

  void _markRead() {
    final lastId = messages
        .where((m) => m.id != null && m.senderId != myId)
        .map((m) => m.id!)
        .fold<int>(0, (a, b) => a > b ? a : b);
    if (lastId == 0) return;

    _socket.emit('message:read', {
      'conversationId': conversationId,
      'lastMessageId': lastId,
    });

    for (var i = 0; i < messages.length; i++) {
      final message = messages[i];
      if (message.senderId != myId && message.status != 'read') {
        messages[i] = message.upgradeStatus('read');
      }
    }
  }

  // -------------------------------------------------------------- realtime

  void _onMessage(Map<String, dynamic> event) {
    if (asInt(event['conversationId']) != conversationId) return;

    final message = Message.fromJson(event);
    final tempId = message.tempId;

    if (tempId != null) {
      final index = messages.indexWhere((m) => m.tempId == tempId);
      if (index != -1) {
        _clearSendWatch(tempId);
        final local = messages[index];
        messages[index] = message.copyWith(
          replyTo: local.replyTo,
          status: generalStatus(message.status, local.status),
        );
        if (message.senderId != myId) _markRead();
        return;
      }
    }

    if (message.id != null &&
        messages.any((m) => m.id == message.id)) {
      return;
    }

    messages.add(message);
    if (message.senderId != myId) {
      _markRead();
      _socket.refreshUnreadCount();
    }
  }

  String generalStatus(String incoming, String current) {
    const rank = {'sending': 0, 'sent': 1, 'delivered': 2, 'read': 3};
    return (rank[incoming] ?? 0) >= (rank[current] ?? 0) ? incoming : current;
  }

  void _onDelivered(Map<String, dynamic> event) {
    if (asInt(event['conversationId']) != conversationId) return;
    final upTo = asInt(event['upToMessageId']);
    for (var i = 0; i < messages.length; i++) {
      final message = messages[i];
      if (message.senderId == myId &&
          message.id != null &&
          message.id! <= upTo) {
        messages[i] = message.upgradeStatus('delivered');
      }
    }
  }

  void _onSeen(Map<String, dynamic> event) {
    if (asInt(event['conversationId']) != conversationId) return;
    final upTo = asInt(event['lastReadMessageId']);
    for (var i = 0; i < messages.length; i++) {
      final message = messages[i];
      if (message.senderId == myId &&
          message.id != null &&
          message.id! <= upTo) {
        messages[i] = message.upgradeStatus('read');
      }
    }
  }

  void _onEdited(Map<String, dynamic> event) {
    final messageId = asInt(event['messageId']);
    final index = messages.indexWhere((m) => m.id == messageId);
    if (index == -1) return;
    messages[index] = messages[index].copyWith(
      content: asStringOrNull(event['newContent']),
      isEdited: true,
    );
  }

  void _onDeleted(Map<String, dynamic> event) {
    final messageId = asInt(event['messageId']);
    final index = messages.indexWhere((m) => m.id == messageId);
    if (index == -1) return;
    messages[index] = messages[index].copyWith(
      isDeleted: true,
      content: null,
      imageUrl: null,
      reactions: const [],
    );
    if (replyTo.value?.id == messageId) replyTo.value = null;
  }

  void _onReacted(Map<String, dynamic> event) {
    final messageId = asInt(event['messageId']);
    final index = messages.indexWhere((m) => m.id == messageId);
    if (index == -1) return;

    final userId = asInt(event['userId']);
    final emoji = asStringOrNull(event['emoji']);
    final action = asString(event['action'], 'added');

    final reactions = [...messages[index].reactions]
      ..removeWhere((reaction) => reaction.userId == userId);

    if (action != 'removed' && emoji != null) {
      final eventName = asStringOrNull(event['username'])?.trim();
      reactions.add(
        MessageReaction(
          userId: userId,
          emoji: emoji,
          // Older server builds do not send the name with the event, so fall
          // back to whoever the id belongs to.
          username: (eventName != null && eventName.isNotEmpty)
              ? eventName
              : userId == myId
                  ? (_auth.user.value?.username ?? 'You')
                  : args.username,
        ),
      );
    }

    messages[index] = messages[index].copyWith(reactions: reactions);
  }

  void _onDisappearUpdated(Map<String, dynamic> event) {
    if (asInt(event['conversationId']) != conversationId) return;
    final mode = asString(event['mode'], disappearMode.value);
    if (mode.isNotEmpty) disappearMode.value = mode;
  }

  /// Changes the conversation's disappearing-messages mode for both sides.
  void setDisappearMode(String mode) {
    _socket.emit('conversation:set-disappear', {
      'conversationId': conversationId,
      'mode': mode,
    });
    disappearMode.value = mode;
  }

  void _onTyping(Map<String, dynamic> event) {
    if (asInt(event['conversationId']) != conversationId) return;
    final userId = asInt(event['userId']);
    if (userId == myId) return;
    otherTyping.value = event['isTyping'] == true;
  }

  void _onError(Map<String, dynamic> event) {
    final tempId = asStringOrNull(event['tempId']);
    if (tempId != null) {
      _clearSendWatch(tempId);
      messages.removeWhere((m) => m.tempId == tempId);
    }
    AppToast.error(asString(event['message'], 'Could not send the message'));
  }

  // ------------------------------------------------------- delivery tracking

  /// A send that never comes back from the server (socket down, no ack) flips
  /// to `failed` so the bubble can offer a retry instead of spinning forever.
  void _watchSend(String tempId) {
    _sendTimers[tempId]?.cancel();
    _sendTimers[tempId] = Timer(const Duration(seconds: 12), () {
      final index = messages.indexWhere((m) => m.tempId == tempId);
      if (index == -1) return;
      if (messages[index].id != null) return;
      messages[index] = messages[index].copyWith(status: 'failed');
    });
  }

  void _clearSendWatch(String tempId) {
    _sendTimers.remove(tempId)?.cancel();
  }

  /// Re-queues a message that never made it (tap on a failed bubble).
  Future<void> retrySend(Message message) async {
    if (message.id != null) return;
    _clearSendWatch(message.tempId ?? '');
    messages.removeWhere((m) => m.tempId == message.tempId);

    if (message.type == 'image' && (message.imageUrl ?? '').isNotEmpty) {
      final tempId = 'tmp-${DateTime.now().microsecondsSinceEpoch}';
      messages.add(
        Message(
          tempId: tempId,
          senderId: myId,
          type: 'image',
          imageUrl: message.imageUrl,
          createdAt: DateTime.now().toUtc().toIso8601String(),
          status: 'sending',
          replyTo: message.replyTo,
          isOptimistic: true,
        ),
      );
      _socket.sendChatMessage({
        'conversationId': conversationId,
        'type': 'image',
        'imageUrl': message.imageUrl,
        'replyToMessageId': message.replyTo?.id,
        'tempId': tempId,
      });
      _watchSend(tempId);
      return;
    }

    await sendText(message.content ?? '');
  }

  /// Pulls the newest page without flashing the skeleton (app resumed, or a
  /// socket event may have been missed while the process was asleep).
  Future<void> refreshQuietly() async {
    try {
      final page = await _repo.messages(conversationId);
      final server = [...page.messages]
        ..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
      final pending = messages
          .where((m) => m.id == null && m.status != 'failed')
          .toList(growable: false);
      final failed = messages
          .where((m) => m.id == null && m.status == 'failed')
          .toList(growable: false);
      messages.assignAll([...server, ...pending, ...failed]);
      nextCursor.value = page.nextCursor ?? '';
      hasMore.value = page.hasMore;
      if (page.disappearMode.isNotEmpty) {
        disappearMode.value = page.disappearMode;
      }
      _markRead();
    } catch (_) {
      // Keep what we have; the next manual load fixes it.
    }
  }

  Message? get lastMessage =>
      messages.isEmpty ? null : messages.last;
}
