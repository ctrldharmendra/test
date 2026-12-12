import 'json_utils.dart';

/// The other participant of a conversation.
class ChatUser {
  const ChatUser({
    required this.id,
    required this.username,
    required this.fullName,
    required this.image,
    this.online = false,
    this.lastSeenAt,
  });

  final int id;
  final String username;
  final String fullName;
  final String image;
  final bool online;

  /// Null when last seen is hidden — either side can turn it off, and the
  /// backend then never sends the timestamp.
  final String? lastSeenAt;

  factory ChatUser.fromJson(Map<String, dynamic> json) => ChatUser(
        id: asInt(json['id']),
        username: asString(json['username']),
        fullName: asString(json['fullName'] ?? json['fullname']),
        image: asString(json['image'] ?? json['dp']),
        online: asBool(json['online']),
        lastSeenAt: asStringOrNull(
          json['lastSeenAt'] ?? json['last_seen_at'],
        ),
      );

  ChatUser copyWith({
    bool? online,
    String? lastSeenAt,
    bool clearLastSeen = false,
  }) => ChatUser(
        id: id,
        username: username,
        fullName: fullName,
        image: image,
        online: online ?? this.online,
        lastSeenAt: clearLastSeen ? null : (lastSeenAt ?? this.lastSeenAt),
      );
}

class LastMessage {
  const LastMessage({
    required this.id,
    required this.senderId,
    required this.type,
    required this.content,
    required this.isDeleted,
    required this.createdAt,
    this.status,
  });

  final int? id;
  final int senderId;
  final String type;
  final String? content;
  final bool isDeleted;
  final String? createdAt;
  final String? status;

  factory LastMessage.fromJson(Map<String, dynamic> json) => LastMessage(
        id: asIntOrNull(json['id']),
        senderId: asInt(json['senderId']),
        type: asString(json['type'], 'text'),
        content: asStringOrNull(json['content']),
        isDeleted: asBool(json['isDeleted']),
        createdAt: asStringOrNull(json['createdAt']),
        status: asStringOrNull(json['status']),
      );

  LastMessage copyWith({String? status}) => LastMessage(
        id: id,
        senderId: senderId,
        type: type,
        content: content,
        isDeleted: isDeleted,
        createdAt: createdAt,
        status: status ?? this.status,
      );

  /// Live socket payload from `message:new`.
  factory LastMessage.fromSocket(Map<String, dynamic> json) => LastMessage(
        id: asIntOrNull(json['id']),
        senderId: asInt(json['senderId']),
        type: asString(json['type'], 'text'),
        content: asStringOrNull(json['content']),
        isDeleted: asBool(json['isDeleted']),
        createdAt: asStringOrNull(json['createdAt']),
      );
}

class LastReaction {
  const LastReaction({
    required this.messageId,
    required this.userId,
    required this.userName,
    required this.emoji,
    required this.messageOwnerId,
    required this.messageSnippet,
    required this.createdAt,
  });

  final int messageId;
  final int userId;
  final String userName;
  final String? emoji;
  final int messageOwnerId;
  final String? messageSnippet;
  final String? createdAt;

  factory LastReaction.fromJson(Map<String, dynamic> json) => LastReaction(
        messageId: asInt(json['messageId']),
        userId: asInt(json['userId']),
        userName: asString(json['userName']),
        emoji: asStringOrNull(json['emoji']),
        messageOwnerId: asInt(json['messageOwnerId']),
        messageSnippet: asStringOrNull(json['messageSnippet']),
        createdAt: asStringOrNull(json['createdAt']),
      );
}

/// Conversation row of the chat list (GET /api/conversations).
class Conversation {
  const Conversation({
    required this.conversationId,
    required this.lastMessageAt,
    required this.unreadCount,
    required this.otherUser,
    this.lastReaction,
    this.lastMessage,
  });

  final int conversationId;
  final String? lastMessageAt;
  final int unreadCount;
  final ChatUser otherUser;
  final LastReaction? lastReaction;
  final LastMessage? lastMessage;

  factory Conversation.fromJson(Map<String, dynamic> json) {
    final reaction = json['lastReaction'];
    final message = json['lastMessage'];
    return Conversation(
      conversationId: asInt(json['conversationId']),
      lastMessageAt: asStringOrNull(json['lastMessageAt']),
      unreadCount: asInt(json['unreadCount']),
      otherUser: ChatUser.fromJson(asMap(json['otherUser'])),
      lastReaction:
          reaction is Map ? LastReaction.fromJson(asMap(reaction)) : null,
      lastMessage: message is Map ? LastMessage.fromJson(asMap(message)) : null,
    );
  }

  Conversation copyWith({
    String? lastMessageAt,
    int? unreadCount,
    ChatUser? otherUser,
    LastReaction? lastReaction,
    bool clearReaction = false,
    LastMessage? lastMessage,
  }) {
    return Conversation(
      conversationId: conversationId,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
      otherUser: otherUser ?? this.otherUser,
      lastReaction: clearReaction ? null : (lastReaction ?? this.lastReaction),
      lastMessage: lastMessage ?? this.lastMessage,
    );
  }
}

/// Reply preview embedded in a message.
class ReplyPreview {
  const ReplyPreview({
    required this.id,
    required this.senderId,
    required this.type,
    required this.content,
    required this.imageUrl,
    required this.isDeleted,
  });

  final int id;
  final int senderId;
  final String type;
  final String? content;
  final String? imageUrl;
  final bool isDeleted;

  factory ReplyPreview.fromJson(Map<String, dynamic> json) => ReplyPreview(
        id: asInt(json['id']),
        senderId: asInt(json['senderId']),
        type: asString(json['type'], 'text'),
        content: asStringOrNull(json['content']),
        imageUrl: asStringOrNull(json['imageUrl']),
        isDeleted: asBool(json['isDeleted']),
      );
}

class MessageReaction {
  const MessageReaction({
    required this.userId,
    required this.emoji,
    this.username,
  });

  final int userId;
  final String emoji;
  final String? username;

  factory MessageReaction.fromJson(Map<String, dynamic> json) =>
      MessageReaction(
        userId: asInt(json['userId']),
        emoji: asString(json['emoji']),
        username: asStringOrNull(json['username']),
      );
}

const Map<String, int> _statusRank = {
  'sending': 0,
  'sent': 1,
  'delivered': 2,
  'read': 3,
};

class Message {
  const Message({
    this.id,
    this.tempId,
    required this.senderId,
    required this.type,
    this.content,
    this.imageUrl,
    this.isEdited = false,
    this.isDeleted = false,
    this.createdAt,
    this.status = 'sent',
    this.replyTo,
    this.reactions = const [],
    this.isOptimistic = false,
  });

  final int? id;
  final String? tempId;
  final int senderId;
  final String type;
  final String? content;
  final String? imageUrl;
  final bool isEdited;
  final bool isDeleted;
  final String? createdAt;
  final String status;
  final ReplyPreview? replyTo;
  final List<MessageReaction> reactions;
  final bool isOptimistic;

  bool get isTemp => id == null;

  factory Message.fromJson(Map<String, dynamic> json) {
    final reply = json['replyTo'];
    return Message(
      id: asIntOrNull(json['id']),
      tempId: asStringOrNull(json['tempId']),
      senderId: asInt(json['senderId']),
      type: asString(json['type'], 'text'),
      content: asStringOrNull(json['content']),
      imageUrl: asStringOrNull(json['imageUrl']),
      isEdited: asBool(json['isEdited']),
      isDeleted: asBool(json['isDeleted']),
      createdAt: asStringOrNull(json['createdAt']),
      status: asString(json['status'], 'sent'),
      replyTo: reply is Map ? ReplyPreview.fromJson(asMap(reply)) : null,
      reactions: asMapList(json['reactions'])
          .map(MessageReaction.fromJson)
          .toList(growable: false),
    );
  }

  Message copyWith({
    int? id,
    String? tempId,
    int? senderId,
    String? type,
    String? content,
    String? imageUrl,
    bool? isEdited,
    bool? isDeleted,
    String? createdAt,
    String? status,
    ReplyPreview? replyTo,
    List<MessageReaction>? reactions,
    bool? isOptimistic,
  }) {
    return Message(
      id: id ?? this.id,
      tempId: tempId ?? this.tempId,
      senderId: senderId ?? this.senderId,
      type: type ?? this.type,
      content: content ?? this.content,
      imageUrl: imageUrl ?? this.imageUrl,
      isEdited: isEdited ?? this.isEdited,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      replyTo: replyTo ?? this.replyTo,
      reactions: reactions ?? this.reactions,
      isOptimistic: isOptimistic ?? this.isOptimistic,
    );
  }

  /// Statuses only ever move forward (events can arrive out of order).
  Message upgradeStatus(String next) {
    final currentRank = _statusRank[status] ?? -1;
    final nextRank = _statusRank[next] ?? -1;
    if (nextRank > currentRank) {
      return copyWith(status: next);
    }
    return this;
  }
}
