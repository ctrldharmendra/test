import '../../core/network/api_client.dart';
import '../models/chat_models.dart';
import '../models/json_utils.dart';

class MessagesPage {
  const MessagesPage({
    required this.messages,
    required this.nextCursor,
    required this.hasMore,
  });

  final List<Message> messages;
  final String? nextCursor;
  final bool hasMore;
}

/// Conversations and messages endpoints.
class ChatRepository {
  ChatRepository(this._api);

  final ApiClient _api;

  /// GET /api/conversations
  Future<List<Conversation>> conversations() async {
    final data = await _api.get('/api/conversations');
    return asMapList(data['conversations']).map(Conversation.fromJson).toList();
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
    int limit = 30,
  }) async {
    final data = await _api.get(
      '/api/conversations/$conversationId/messages',
      query: {'cursor': cursor, 'limit': limit},
    );
    return MessagesPage(
      messages: asMapList(data['messages']).map(Message.fromJson).toList(),
      nextCursor: asStringOrNull(data['nextCursor']),
      hasMore: asBool(data['hasMore']),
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
