import 'dart:async';

import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/utils/app_toast.dart';
import '../../core/widgets/app_busy.dart';
import '../../routes/app_routes.dart';
import '../../data/models/chat_models.dart';
import '../../data/models/json_utils.dart';
import '../../data/repositories/chat_repository.dart';
import '../auth/auth_controller.dart';

/// Conversation list state plus the realtime bookkeeping the web keeps in
/// Redux (messagesSlice / onlineuserSlice / unreadCountSlice).
class ChatsController extends GetxController {
  ChatsController(this._repo, this._socket, this._auth);

  final ChatRepository _repo;
  final SocketService _socket;
  final AuthController _auth;

  final RxList<Conversation> conversations = <Conversation>[].obs;
  final RxBool loading = true.obs;
  final RxString error = ''.obs;

  /// Server-side pagination: 20 threads per page, more on demand.
  final RxInt page = 1.obs;
  final RxBool hasMore = false.obs;
  final RxBool loadingMore = false.obs;

  /// Local filter of the list (full name or @username), like the web's
  /// conversation search box.
  final RxString query = ''.obs;

  List<Conversation> get visibleConversations {
    final needle = query.value.trim().toLowerCase();
    if (needle.isEmpty) return conversations;
    return conversations.where((conversation) {
      final user = conversation.otherUser;
      return user.fullName.toLowerCase().contains(needle) ||
          user.username.toLowerCase().contains(needle);
    }).toList(growable: false);
  }

  void setQuery(String value) => query.value = value;

  final List<StreamSubscription<Map<String, dynamic>>> _subs = [];

  Timer? _presenceRefresh;

  @override
  void onInit() {
    super.onInit();
    fetch();

    _subs.add(_socket.on('user:status-changed').listen(_onPresenceChanged));
    _subs.add(_socket.on('message:new').listen(_onMessage));
    _subs.add(_socket.on('conversation:reaction-updated').listen(_onReaction));
    _subs.add(_socket.on('message:delivered').listen(_onStatus));
    _subs.add(_socket.on('message:seen').listen(_onStatus));
    _subs.add(
      _socket.on(SocketService.appResumedEvent).listen((_) {
        fetch(silent: true);
      }),
    );
  }

  @override
  void onClose() {
    _presenceRefresh?.cancel();
    for (final sub in _subs) {
      sub.cancel();
    }
    super.onClose();
  }

  /// Someone went offline: last seen is per-viewer, so ask the server for the
  /// rows instead of guessing. Debounced because a burst of disconnects should
  /// cost one request, not one each.
  void _onPresenceChanged(Map<String, dynamic> event) {
    if (event['isOnline'] == true) return;
    _presenceRefresh?.cancel();
    _presenceRefresh = Timer(const Duration(milliseconds: 900), () {
      _mergeLastSeen();
    });
  }

  Future<void> _mergeLastSeen() async {
    try {
      final result = await _repo.conversations(limit: 50);
      final latest = <int, String?>{
        for (final conversation in result.conversations)
          conversation.conversationId: conversation.otherUser.lastSeenAt,
      };

      var changed = false;
      final next = conversations.map((conversation) {
        if (!latest.containsKey(conversation.conversationId)) return conversation;
        final seen = latest[conversation.conversationId];
        if (seen == conversation.otherUser.lastSeenAt) return conversation;
        changed = true;
        return conversation.copyWith(
          otherUser: conversation.otherUser.copyWith(
            lastSeenAt: seen,
            clearLastSeen: seen == null,
          ),
        );
      }).toList();

      if (changed) conversations.assignAll(next);
    } catch (_) {
      // Presence is decoration; a failed refresh keeps the previous text.
    }
  }

  Future<void> fetch({bool silent = false}) async {
    if (!silent) loading.value = true;
    error.value = '';
    try {
      final result = await _repo.conversations(page: 1);
      conversations.assignAll(_sorted(result.conversations));
      page.value = result.page;
      hasMore.value = result.hasMore;
    } on ApiException catch (exception) {
      error.value = exception.message;
    } catch (_) {
      error.value = 'Failed to load chats';
    } finally {
      loading.value = false;
    }
  }

  /// Next page of threads, appended in the same order the server returned.
  Future<void> loadMore() async {
    if (loading.value || loadingMore.value || !hasMore.value) return;

    loadingMore.value = true;
    try {
      final next = page.value + 1;
      final result = await _repo.conversations(page: next);
      final existing = conversations.map((c) => c.conversationId).toSet();
      final merged = [
        ...conversations,
        ...result.conversations.where(
          (conversation) => !existing.contains(conversation.conversationId),
        ),
      ];
      conversations.assignAll(_sorted(merged));
      page.value = result.page;
      hasMore.value = result.hasMore;
    } catch (_) {
      // The next scroll retries.
    } finally {
      loadingMore.value = false;
    }
  }

  List<Conversation> _sorted(List<Conversation> list) {
    final copy = [...list];
    copy.sort((a, b) {
      final left = DateTime.tryParse(a.lastMessageAt ?? '') ?? DateTime(1970);
      final right = DateTime.tryParse(b.lastMessageAt ?? '') ?? DateTime(1970);
      return right.compareTo(left);
    });
    return copy;
  }

  void _onMessage(Map<String, dynamic> event) {
    final conversationId = asInt(event['conversationId']);
    if (conversationId == 0) return;

    final me = _auth.user.value?.id ?? 0;
    final senderId = asInt(event['senderId']);
    final isMine = senderId == me;
    final isActive = _socket.activeConversationId == conversationId;

    final position =
        conversations.indexWhere((c) => c.conversationId == conversationId);

    if (position == -1) {
      // A brand new conversation — reload so we get the other user's details.
      fetch(silent: true);
      return;
    }

    final current = conversations[position];
    final updated = current.copyWith(
      lastMessageAt: asStringOrNull(event['createdAt']) ?? current.lastMessageAt,
      lastMessage: LastMessage.fromSocket(event),
      unreadCount: isMine || isActive ? current.unreadCount : current.unreadCount + 1,
    );

    conversations.removeAt(position);
    conversations.insert(0, updated);
  }

  void _onReaction(Map<String, dynamic> event) {
    final conversationId = asInt(event['conversationId']);
    final position =
        conversations.indexWhere((c) => c.conversationId == conversationId);
    if (position == -1) return;

    final current = conversations[position];
    if (asStringOrNull(event['emoji']) == null) {
      conversations[position] = current.copyWith(clearReaction: true);
      return;
    }

    conversations[position] = current.copyWith(
      lastReaction: LastReaction(
        messageId: asInt(event['messageId']),
        userId: asInt(event['reactorId']),
        userName: asString(event['reactorName']),
        emoji: asStringOrNull(event['emoji']),
        messageOwnerId: asInt(event['messageOwnerId']),
        messageSnippet: asStringOrNull(event['messageSnippet']),
        createdAt: asStringOrNull(event['createdAt']),
      ),
      lastMessageAt: asStringOrNull(event['createdAt']) ?? current.lastMessageAt,
    );
  }

  void _onStatus(Map<String, dynamic> event) {
    final conversationId = asInt(event['conversationId']);
    final position =
        conversations.indexWhere((c) => c.conversationId == conversationId);
    if (position == -1) return;

    final current = conversations[position];
    final message = current.lastMessage;
    if (message == null) return;

    final status = event.containsKey('readByUserId') ? 'read' : 'delivered';
    conversations[position] = current.copyWith(
      unreadCount: status == 'read' && event['readByUserId'] == _auth.user.value?.id
          ? 0
          : current.unreadCount,
      lastMessage: message.copyWith(status: status),
    );
  }

  void clearUnread(int conversationId) {
    final position =
        conversations.indexWhere((c) => c.conversationId == conversationId);
    if (position == -1) return;
    conversations[position] =
        conversations[position].copyWith(unreadCount: 0);
  }

  bool isOnline(int userId) => _socket.onlineUserIds.contains(userId);

  /// Opens (or creates) the conversation with [userId] then pushes the room.
  ///
  /// Creating a conversation is a server round-trip (and a private account can
  /// take a while to answer with "not allowed"), so the busy overlay keeps the
  /// tap from looking dead until the room opens or the error toast appears.
  Future<bool> startConversation({
    required int userId,
    required String username,
    required String fullName,
    required String image,
    String? lastSeenAt,
  }) async {
    try {
      final id = await AppBusy.run(
        () => _repo.createConversation(userId),
        message: 'Opening chat…',
      );
      return await openConversation(
        conversationId: id,
        userId: userId,
        username: username,
        fullName: fullName,
        image: image,
        lastSeenAt: lastSeenAt,
      );
    } on ApiException catch (exception) {
      AppToast.error(exception.message, title: 'Chat');
      return false;
    } catch (_) {
      AppToast.error('Could not start the chat', title: 'Chat');
      return false;
    }
  }

  /// Opens the room screen, then refreshes the list so the last message, tick
  /// and unread badge are correct when the user comes back.
  Future<bool> openConversation({
    required int conversationId,
    required int userId,
    required String username,
    required String fullName,
    required String image,
    String? lastSeenAt,
  }) async {
    clearUnread(conversationId);
    await Get.toNamed(
      AppRoutes.chatRoom,
      arguments: {
        'conversationId': conversationId,
        'userId': userId,
        'username': username,
        'fullName': fullName,
        'image': image,
        'lastSeenAt': lastSeenAt,
      },
    );
    await fetch(silent: true);
    await _socket.refreshUnreadCount();
    return true;
  }
}
