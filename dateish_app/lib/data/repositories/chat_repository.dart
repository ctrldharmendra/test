import '../../core/network/api_client.dart';
import '../models/chat_models.dart';
import '../models/json_utils.dart';

class ConversationsPage {
  const ConversationsPage({
    required this.conversations,
    required this.page,
    required this.hasMore,
  });

  final List<Conversation> conversations;
  final int page;
  final bool hasMore;
}

class MessagesPage {
  const MessagesPage({
    required this.messages,
    required this.nextCursor,
    required this.hasMore,
    this.disappearMode = 'off',
  });

  final List<Message> messages;
  final String? nextCursor;
  final bool hasMore;

  /// `off` | `5h` | `12h` | `24h` | `after_read`
  final String disappearMode;
}

/// Conversations and messages endpoints.
class ChatRepository {
  ChatRepository(this._api);

  final ApiClient _api;

  /// GET /api/conversations — one page at a time so the tab opens instantly.
  Future<ConversationsPage> conversations({
    int page = 1,
    int limit = 20,
  }) async {
    final data = await _api.get(
      '/api/conversations',
      query: {'page': page, 'limit': limit},
    );
    return ConversationsPage(
      conversations: asMapList(
        data['conversations'],
      ).map(Conversation.fromJson).toList(),
      page: asInt(data['page'], page),
      hasMore: asBool(data['hasMore']),
    );
  }

  /// POST /api/conversations — returns the existing or freshly created id.
  Future<int> createConversation(int targetUserId) async {
    final data = await _api.post(
      '/api/conversations',
      body: {'targetUserId': targetUserId},
    );
    return asInt(data['conversationId']);
  }

  /// GET /api/conversations/:id/messages (cursor = created_at of oldest loaded)
  Future<MessagesPage> messages(
    int conversationId, {
    String? cursor,
    // Small first page so opening a chat is instant; older messages are
    // fetched on demand while scrolling up.
    int limit = 20,
  }) async {
    final data = await _api.get(
      '/api/conversations/$conversationId/messages',
      query: {'cursor': cursor, 'limit': limit},
    );
    return MessagesPage(
      messages: asMapList(data['messages']).map(Message.fromJson).toList(),
      nextCursor: asStringOrNull(data['nextCursor']),
      hasMore: asBool(data['hasMore']),
      disappearMode: asString(data['disappearMode'], 'off'),
    );
  }

  /// POST /api/messages/upload-image
  Future<String> uploadMessageImage({
    required String filePath,
    required String fileName,
    String? mimeType,
  }) async {
    final data = await _api.uploadFile(
      path: '/api/messages/upload-image',
      field: 'image',
      filePath: filePath,
      fileName: fileName,
      mimeType: mimeType,
    );
    return asString(data['imageUrl']);
  }

  /// GET /api/messages/unread-count
  Future<int> unreadCount() async {
    final data = await _api.get('/api/messages/unread-count');
    return asInt(data['totalUnreadCount']);
  }
}
