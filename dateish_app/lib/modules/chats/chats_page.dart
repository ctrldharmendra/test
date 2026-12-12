import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/realtime/socket_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_date.dart';
import '../../core/utils/di.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/message_status.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/chat_models.dart';
import '../../data/repositories/chat_repository.dart';
import '../auth/auth_controller.dart';
import 'chats_controller.dart';
import 'new_chat_sheet.dart';

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key});

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  late final ChatsController _controller = ensurePut<ChatsController>(
    () => ChatsController(
      Get.find<ChatRepository>(),
      Get.find<SocketService>(),
      Get.find<AuthController>(),
    ),
  );
  final TextEditingController _search = TextEditingController();
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 320) _controller.loadMore();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 8, 4),
              child: Row(
                children: [
                  const Text(
                    'Messages',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'New message',
                    onPressed: NewChatSheet.show,
                    icon: const Icon(Icons.edit_square, size: 19),
                  ),
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: () => _controller.fetch(silent: true),
                    icon: const Icon(Icons.refresh, size: 19),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                controller: _search,
                onChanged: _controller.setQuery,
                textInputAction: TextInputAction.search,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search conversations...',
                  hintStyle: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.3),
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    size: 19,
                    color: Colors.white.withValues(alpha: 0.4),
                  ),
                  suffixIcon: Obx(
                    () => _controller.query.value.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            icon: const Icon(Icons.close, size: 15),
                            onPressed: () {
                              _search.clear();
                              _controller.setQuery('');
                            },
                          ),
                  ),
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.card,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Obx(() {
                if (_controller.loading.value) {
                  return const ChatsSkeleton();
                }
                if (_controller.error.value.isNotEmpty &&
                    _controller.conversations.isEmpty) {
                  return ErrorState(
                    message: _controller.error.value,
                    onRetry: _controller.fetch,
                  );
                }

                final conversations = _controller.visibleConversations;

                if (conversations.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () => _controller.fetch(silent: true),
                    color: AppColors.accent,
                    child: ListView(
                      children: [
                        const SizedBox(height: 80),
                        EmptyState(
                          icon: _controller.query.value.isEmpty
                              ? Icons.chat_bubble_outline
                              : Icons.search_off,
                          title: _controller.query.value.isEmpty
                              ? 'No conversations yet'
                              : 'No chats match your search',
                          description: _controller.query.value.isEmpty
                              ? 'Start a chat with anyone from here, or from their profile.'
                              : 'Try a different name or @username.',
                          action: _controller.query.value.isEmpty
                              ? FilledButton.icon(
                                  onPressed: NewChatSheet.show,
                                  icon: const Icon(Icons.add, size: 16),
                                  label: const Text('New message'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.accent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => _controller.fetch(silent: true),
                  color: AppColors.accent,
                  child: ListView.separated(
                    controller: _scroll,
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: conversations.length +
                        (_controller.hasMore.value ? 1 : 0),
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      thickness: 1,
                      color: AppColors.border(0.06),
                      indent: 78,
                    ),
                    itemBuilder: (_, index) {
                      if (index >= conversations.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        );
                      }
                      final conversation = conversations[index];
                      return _ConversationTile(
                        conversation: conversation,
                        online: _controller.isOnline(
                          conversation.otherUser.id,
                        ),
                        onTap: () => _controller.openConversation(
                          conversationId: conversation.conversationId,
                          userId: conversation.otherUser.id,
                          username: conversation.otherUser.username,
                          fullName: conversation.otherUser.fullName,
                          image: conversation.otherUser.image,
                          lastSeenAt: conversation.otherUser.lastSeenAt,
                        ),
                      );
                    },
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.online,
    required this.onTap,
  });

  final Conversation conversation;
  final bool online;
  final VoidCallback onTap;

  String _preview(int myId) {
    // Reactions outrank the last message in the preview, exactly like the web's
    // ChatList: "You reacted ❤️ to …" / "Ana reacted ❤️ to your message".
    final reaction = conversation.lastReaction;
    if (reaction != null) {
      final name = reaction.userName.isEmpty ? 'Someone' : reaction.userName;
      final snippet = (reaction.messageSnippet ?? '').isEmpty
          ? 'a message'
          : '\u201C${reaction.messageSnippet}\u201D';
      final mine = reaction.messageOwnerId == myId;
      if (reaction.userId == myId) {
        return 'You reacted ${reaction.emoji} to ${mine ? 'your message' : snippet}';
      }
      if (mine) {
        return '$name reacted ${reaction.emoji} to your message';
      }
      return '$name reacted ${reaction.emoji} to $snippet';
    }

    final message = conversation.lastMessage;
    if (message == null) return 'Say hi 👋';
    if (message.isDeleted) return 'This message was deleted';
    if (message.type == 'image') return '📷 Photo';
    return message.content ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final other = conversation.otherUser;
    final hasUnread = conversation.unreadCount > 0;
    final myId = Get.find<AuthController>().user.value?.id ?? 0;
    final mine = messageFromMe(myId);
    final message = conversation.lastMessage;
    final showTick = mine &&
        !hasUnread &&
        conversation.lastReaction == null &&
        !(message?.isDeleted ?? true);

    // Empty while they are online (the dot says it) or when either side hid
    // last seen.
    final lastSeen = online ? '' : AppDate.lastSeenLabel(other.lastSeenAt);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
        child: Row(
          children: [
            Avatar(
              imageUrl: other.image,
              size: 48,
              name: other.fullName.isNotEmpty ? other.fullName : other.username,
              online: online,
              showOnlineDot: true,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          other.fullName.isEmpty ? other.username : other.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight:
                                hasUnread ? FontWeight.w700 : FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        AppDate.notificationTime(conversation.lastMessageAt),
                        style: TextStyle(
                          fontSize: 10,
                          color: hasUnread
                              ? AppColors.accent
                              : Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (showTick) ...[
                        MessageStatusIcon(
                          status: message?.status ?? 'sent',
                          size: 13,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          _preview(myId),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: hasUnread
                                ? Colors.white.withValues(alpha: 0.8)
                                : Colors.white.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                      if (hasUnread)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: CountBadge(
                            count: conversation.unreadCount,
                            height: 18,
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                  if (lastSeen.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      lastSeen,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.white.withValues(alpha: 0.32),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool messageFromMe(int myId) {
    final message = conversation.lastMessage;
    if (message == null) return false;
    return message.senderId == myId;
  }
}
