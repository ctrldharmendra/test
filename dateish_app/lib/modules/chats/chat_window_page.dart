import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/network/api_client.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_date.dart';
import '../../core/utils/app_toast.dart';
import '../../core/utils/di.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/image_viewer.dart';
import '../../core/widgets/message_status.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/chat_models.dart';
import '../../data/repositories/chat_repository.dart';
import '../../routes/app_routes.dart';
import '../auth/auth_controller.dart';
import 'chat_window_controller.dart';

const List<String> _quickReactions = ['❤️', '😂', '😮', '😢', '👍', '🔥'];

class ChatWindowPage extends StatefulWidget {
  const ChatWindowPage({super.key});

  @override
  State<ChatWindowPage> createState() => _ChatWindowPageState();
}

class _ChatWindowPageState extends State<ChatWindowPage> {
  late final ChatWindowController _controller;
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final FocusNode _focus = FocusNode();
  int _lastCount = 0;
  Object? _lastTail;
  final Map<Object, GlobalKey> _bubbleKeys = {};
  int? _highlightedId;

  @override
  void initState() {
    super.initState();
    final args = _readArgs();
    _controller = ensurePut<ChatWindowController>(
      () => ChatWindowController(
        Get.find<ChatRepository>(),
        Get.find<SocketService>(),
        Get.find<AuthController>(),
        args,
      ),
      tag: 'chat-${args.conversationId}',
    );

    _controller.messages.listen(_onMessagesChanged);

    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    Get.delete<ChatWindowController>(tag: 'chat-${_controller.conversationId}');
    super.dispose();
  }

  ChatWindowArgs _readArgs() {
    final raw = Get.arguments;
    if (raw is Map) {
      return (
        conversationId: (raw['conversationId'] as num?)?.toInt() ?? 0,
        userId: (raw['userId'] as num?)?.toInt() ?? 0,
        username: '${raw['username'] ?? ''}',
        fullName: '${raw['fullName'] ?? ''}',
        image: '${raw['image'] ?? ''}',
        lastSeenAt: raw['lastSeenAt'] == null ? null : '${raw['lastSeenAt']}',
      );
    }
    return (
      conversationId: 0,
      userId: 0,
      username: '',
      fullName: '',
      image: '',
      lastSeenAt: null,
    );
  }

  void _onScroll() {
    if (_scroll.position.pixels <= 80) {
      _controller.loadMore();
    }
  }

  /// Only follow the conversation when something was actually appended at the
  /// bottom. An older page prepended at the top must leave the reader looking
  /// at the exact bubble they were on.
  void _onMessagesChanged(List<Message> list) {
    final previousCount = _lastCount;
    final previousMax = _scroll.hasClients
        ? _scroll.position.maxScrollExtent
        : 0.0;
    final previousOffset = _scroll.hasClients ? _scroll.position.pixels : 0.0;
    _lastCount = list.length;

    if (list.isEmpty) {
      _lastTail = null;
      return;
    }

    final tail = list.last.id ?? list.last.tempId;
    final appended = tail != _lastTail;
    _lastTail = tail;

    if (appended) {
      final mine = list.last.senderId == _controller.myId;
      final nearBottom = !_scroll.hasClients
          ? true
          : previousMax - previousOffset < 140;
      if (previousCount == 0 || mine || nearBottom) _scrollToBottom();
      return;
    }

    if (list.length > previousCount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final delta = _scroll.position.maxScrollExtent - previousMax;
        if (delta <= 0) return;
        _scroll.jumpTo(previousOffset + delta);
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send() async {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    _input.clear();
    HapticFeedback.lightImpact();
    await _controller.sendText(text);
  }

  @override
  Widget build(BuildContext context) {
    final other = _controller.otherUser;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        titleSpacing: 0,
        actions: [
          Obx(() {
            final mode = _controller.disappearMode.value;
            final active = mode != 'off' && mode.isNotEmpty;
            return IconButton(
              onPressed: _showDisappearOptions,
              icon: Icon(
                active ? Icons.timer : Icons.timer_outlined,
                size: 19,
                color: active ? AppColors.accent : Colors.white70,
              ),
              tooltip: 'Disappearing messages',
            );
          }),
        ],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: Get.back,
        ),
        title: GestureDetector(
          onTap: () => Get.toNamed(
            AppRoutes.userProfile,
            arguments: {'username': other.username, 'source': 'chat'},
          ),
          child: Row(
            children: [
              Avatar(
                imageUrl: other.image,
                size: 36,
                name: other.fullName.isEmpty ? other.username : other.fullName,
                online: _controller.otherOnline.value,
                showOnlineDot: true,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Obx(() {
                  final typing = _controller.otherTyping.value;
                  final online =
                      _controller.otherOnline.value ||
                      Get.find<SocketService>().onlineUserIds.contains(
                        other.id,
                      );
                  // Seeded from the navigation args, then refreshed whenever the
                  // other person disconnects.
                  final lastSeen = AppDate.lastSeenLabel(
                    _controller.otherLastSeenAt.value,
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        other.fullName.isEmpty
                            ? other.username
                            : other.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        typing
                            ? 'typing...'
                            : online
                            ? 'Online'
                            : lastSeen.isEmpty
                            ? 'Offline'
                            : lastSeen,
                        style: TextStyle(
                          fontSize: 10,
                          color: typing
                              ? AppColors.accent
                              : online
                              ? AppColors.online
                              : Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          _ConnectionBanner(socket: Get.find<SocketService>()),
          _DisappearBanner(controller: _controller),
          Expanded(
            child: Obx(() {
              if (_controller.loading.value) {
                return const ChatSkeleton();
              }
              if (_controller.error.value.isNotEmpty &&
                  _controller.messages.isEmpty) {
                return ErrorState(
                  message: _controller.error.value,
                  onRetry: _controller.load,
                );
              }

              return ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                itemCount: _controller.messages.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    if (_controller.loadingMore.value) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Center(
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      );
                    }
                    if (!_controller.hasMore.value &&
                        _controller.messages.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 80),
                        child: Column(
                          children: [
                            Avatar(
                              imageUrl: other.image,
                              size: 62,
                              name: other.username,
                              ring: true,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              other.fullName.isEmpty
                                  ? other.username
                                  : other.fullName,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Say hi to start the conversation',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white.withValues(alpha: 0.4),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  }

                  final message = _controller.messages[index - 1];
                  final previous = index > 1
                      ? _controller.messages[index - 2]
                      : null;
                  final mine = message.senderId == _controller.myId;
                  final bubbleKey = _bubbleKeys.putIfAbsent(
                    message.id ?? message.tempId ?? '$message',
                    () => GlobalKey(),
                  );

                  return MessageBubble(
                    key: bubbleKey,
                    message: message,
                    highlighted:
                        _highlightedId != null && _highlightedId == message.id,
                    onReply: () => _startReply(message),
                    onTapReply: message.replyTo == null
                        ? null
                        : () => _scrollToMessage(message.replyTo!.id),
                    mine: mine,
                    showAvatar:
                        !mine &&
                        (previous == null ||
                            previous.senderId != message.senderId),
                    otherImage: other.image,
                    otherName: other.username,
                    onOpenImage: message.imageUrl == null
                        ? null
                        : () => Get.to(
                            () => ImageViewerPage(
                              imageUrl: message.imageUrl,
                              username: other.username,
                              avatarUrl: other.image,
                              showLike: false,
                            ),
                          ),
                    onRetry: mine && message.status == 'failed'
                        ? () => _controller.retrySend(message)
                        : null,
                    onLongPress: mine && message.id == null
                        ? null
                        : () => _showMessageActions(message),
                    onTapReactions: message.reactions.isEmpty
                        ? null
                        : () => _showReactions(message),
                    myUserId: _controller.myId,
                  );
                },
              );
            }),
          ),
          Obx(
            () => _controller.otherTyping.value
                ? Padding(
                    padding: const EdgeInsets.only(left: 20, bottom: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${other.username} is typing...',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontStyle: FontStyle.italic,
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          _ReplyBanner(controller: _controller),
          _Composer(
            controller: _controller,
            input: _input,
            focus: _focus,
            onSend: _send,
          ),
        ],
      ),
    );
  }

  /// Off / 5h / 12h / 24h — the same modes the web offers.
  void _showDisappearOptions() {
    const options = <String, String>{
      'off': 'Off',
      '5h': '5 hours',
      '12h': '12 hours',
      '24h': '24 hours',
    };
    final current = _controller.disappearMode.value;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.menu,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Disappearing messages',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'New messages disappear for both of you after the time you pick.',
                style: TextStyle(
                  fontSize: 10.5,
                  color: Colors.white.withValues(alpha: 0.45),
                ),
              ),
              const SizedBox(height: 10),
              ...options.entries.map(
                (entry) => ListTile(
                  dense: true,
                  leading: Icon(
                    entry.key == current
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: entry.key == current
                        ? AppColors.accent
                        : Colors.white38,
                  ),
                  title: Text(
                    entry.value,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _controller.setDisappearMode(entry.key);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Swiping a bubble sideways starts a reply to it.
  void _startReply(Message message) {
    HapticFeedback.selectionClick();
    _controller.setReplyTo(message);
    _focus.requestFocus();
  }

  /// Jumps to the message a reply points at, loading older pages first if it
  /// has not been fetched yet, then flashes it so it is easy to spot.
  Future<void> _scrollToMessage(int messageId) async {
    for (var attempt = 0; attempt < 25; attempt++) {
      final bubbleContext = _bubbleKeys[messageId]?.currentContext;
      if (bubbleContext != null) {
        if (!bubbleContext.mounted) return;
        await Scrollable.ensureVisible(
          bubbleContext,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeInOut,
          alignment: 0.4,
        );
        if (!mounted) return;
        setState(() => _highlightedId = messageId);
        Future<void>.delayed(const Duration(milliseconds: 1500), () {
          if (mounted && _highlightedId == messageId) {
            setState(() => _highlightedId = null);
          }
        });
        return;
      }
      if (!_controller.hasMore.value || _controller.loadingMore.value) {
        AppToast.info(
          title: 'Reply',
          message: 'The original message is no longer available.',
        );
        return;
      }
      await _controller.loadMore();
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
  }

  /// Who reacted with what — opened by tapping the reaction chip.
  void _showReactions(Message message) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.menu,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Reactions',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              ...message.reactions.map(
                (reaction) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Text(
                        reaction.emoji,
                        style: const TextStyle(fontSize: 16),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _reactionName(reaction),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "You" for own reactions, otherwise the reactor's name.
  String _reactionName(MessageReaction reaction) {
    if (reaction.userId == _controller.myId) return 'You';
    final username = reaction.username?.trim() ?? '';
    if (username.isNotEmpty) return username;
    final other = _controller.otherUser;
    return other.username.isNotEmpty ? other.username : 'Someone';
  }

  void _showMessageActions(Message message) {
    final mine = message.senderId == _controller.myId;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.menu,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        Future<void> react(String emoji) async {
          Navigator.pop(sheetContext);
          _controller.react(message, emoji);
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: _quickReactions
                      .map(
                        (emoji) => GestureDetector(
                          onTap: () => react(emoji),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.border(0.06),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 20),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 12),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.reply, size: 19),
                  title: const Text('Reply', style: TextStyle(fontSize: 13)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _controller.setReplyTo(message);
                  },
                ),
                if (mine && message.type == 'text' && !message.isDeleted)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.edit_outlined, size: 19),
                    title: const Text('Edit', style: TextStyle(fontSize: 13)),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _promptEdit(message);
                    },
                  ),
                if (mine && !message.isDeleted)
                  ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.delete_outline,
                      size: 19,
                      color: AppColors.accent,
                    ),
                    title: const Text(
                      'Delete',
                      style: TextStyle(fontSize: 13, color: AppColors.accent),
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _controller.deleteMessage(message);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _promptEdit(Message message) async {
    final controller = TextEditingController(text: message.content ?? '');
    final result = await Get.dialog<String>(
      AlertDialog(
        title: const Text('Edit message', style: TextStyle(fontSize: 15)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'Message'),
        ),
        actions: [
          TextButton(onPressed: Get.back, child: const Text('Cancel')),
          TextButton(
            onPressed: () => Get.back(result: controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && result.trim().isNotEmpty) {
      _controller.editMessage(message, result);
    }
  }
}

/// Shown while the realtime connection is down. Messages typed in the meantime
/// are queued and flushed as soon as the socket registers again.
class _ConnectionBanner extends StatelessWidget {
  const _ConnectionBanner({required this.socket});

  final SocketService socket;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (socket.connected.value) return const SizedBox.shrink();

      return Container(
        width: double.infinity,
        color: AppColors.accent.withValues(alpha: 0.12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            const SizedBox(
              width: 11,
              height: 11,
              child: CircularProgressIndicator(
                strokeWidth: 1.6,
                valueColor: AlwaysStoppedAnimation(AppColors.accent),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Reconnecting… messages you send will go out automatically',
                style: TextStyle(
                  fontSize: 10.5,
                  color: AppColors.accent.withValues(alpha: 0.95),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// Thin strip that reminds both sides that messages are disappearing.
class _DisappearBanner extends StatelessWidget {
  const _DisappearBanner({required this.controller});

  final ChatWindowController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final mode = controller.disappearMode.value;
      if (mode == 'off' || mode.isEmpty) return const SizedBox.shrink();

      final label = switch (mode) {
        '5h' => '5 hours',
        '12h' => '12 hours',
        '24h' => '24 hours',
        'after_read' => 'after reading',
        _ => mode,
      };

      return Container(
        width: double.infinity,
        color: AppColors.accent.withValues(alpha: 0.08),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: Row(
          children: [
            const Icon(Icons.timer_outlined, size: 12, color: AppColors.accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Disappearing messages: $label',
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.accent.withValues(alpha: 0.95),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _ReplyBanner extends StatelessWidget {
  const _ReplyBanner({required this.controller});

  final ChatWindowController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final message = controller.replyTo.value;
      if (message == null) return const SizedBox.shrink();

      return Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(10),
          border: Border(left: BorderSide(color: AppColors.pink, width: 3)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.senderId == controller.myId
                        ? 'You'
                        : controller.otherUser.username,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.pink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message.type == 'image'
                        ? '📷 Photo'
                        : (message.content ?? ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 16),
              onPressed: () => controller.setReplyTo(null),
            ),
          ],
        ),
      );
    });
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.input,
    required this.focus,
    required this.onSend,
  });

  final ChatWindowController controller;
  final TextEditingController input;
  final FocusNode focus;
  final Future<void> Function() onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 8,
        right: 8,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF0C0C0C),
        border: Border(top: BorderSide(color: AppColors.border(0.07))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Obx(
              () => IconButton(
                onPressed: controller.uploading.value
                    ? null
                    : controller.sendImage,
                icon: controller.uploading.value
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.image_outlined,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
              ),
            ),
            Expanded(
              child: TextField(
                controller: input,
                focusNode: focus,
                onChanged: controller.onInputChanged,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'Message...',
                  hintStyle: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.35),
                  ),
                  filled: true,
                  fillColor: AppColors.card,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () async {
                await onSend();
                focus.requestFocus();
              },
              child: Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  gradient: AppColors.primaryButton,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.send_rounded, size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    required this.showAvatar,
    required this.otherImage,
    required this.otherName,
    this.onOpenImage,
    this.onLongPress,
    this.onRetry,
    this.onReply,
    this.onTapReply,
    this.onTapReactions,
    this.myUserId = 0,
    this.highlighted = false,
  });

  final Message message;
  final bool mine;
  final bool showAvatar;
  final String otherImage;
  final String otherName;
  final VoidCallback? onOpenImage;
  final VoidCallback? onLongPress;
  final VoidCallback? onRetry;

  /// Triggers a reply (a sideways swipe on the bubble).
  final VoidCallback? onReply;

  /// Jumps to the message quoted by this bubble's reply preview.
  final VoidCallback? onTapReply;

  /// Opens the list of people who reacted to this bubble.
  final VoidCallback? onTapReactions;

  /// Logged-in user id, used to label own reactions as "You".
  final int myUserId;

  /// Briefly highlighted after jumping here from a reply.
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final image = ApiClient.resolveMediaUrl(message.imageUrl);

    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.72,
      ),
      padding: message.type == 'image'
          ? const EdgeInsets.all(4)
          : const EdgeInsets.fromLTRB(12, 8, 10, 7),
      decoration: BoxDecoration(
        gradient: mine ? AppColors.primaryButton : null,
        color: mine ? null : AppColors.card,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(mine ? 16 : 4),
          bottomRight: Radius.circular(mine ? 4 : 16),
        ),
        border: highlighted
            ? Border.all(color: AppColors.pink, width: 1.6)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (message.replyTo != null)
            GestureDetector(
              onTap: onTapReply,
              behavior: HitTestBehavior.opaque,
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(7),
                  border: Border(
                    left: BorderSide(
                      color: Colors.white.withValues(alpha: 0.6),
                      width: 2.5,
                    ),
                  ),
                ),
                child: Text(
                  message.replyTo!.isDeleted
                      ? 'Message deleted'
                      : message.replyTo!.type == 'image'
                      ? '📷 Photo'
                      : (message.replyTo!.content ?? ''),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
              ),
            ),
          if (message.isDeleted)
            Text(
              'This message was deleted',
              style: TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: Colors.white.withValues(alpha: 0.55),
              ),
            )
          else if (message.type == 'image' && image.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: GestureDetector(
                onTap: onOpenImage,
                child: CachedNetworkImage(
                  imageUrl: image,
                  width: 210,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => const SizedBox(
                    width: 210,
                    height: 160,
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ),
                  errorWidget: (_, _, _) => Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white.withValues(alpha: 0.4),
                  ),
                ),
              ),
            )
          else if (message.type == 'text')
            Text(
              message.content ?? '',
              style: const TextStyle(fontSize: 13, height: 1.35),
            ),
          const SizedBox(height: 3),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (message.isEdited && !message.isDeleted)
                Text(
                  'edited ',
                  style: TextStyle(
                    fontSize: 8.5,
                    fontStyle: FontStyle.italic,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
              Text(
                AppDate.messageTime(message.createdAt),
                style: TextStyle(
                  fontSize: 8.5,
                  color: Colors.white.withValues(alpha: 0.65),
                ),
              ),
              if (mine) ...[
                const SizedBox(width: 4),
                MessageStatusIcon(status: message.status, size: 12),
              ],
            ],
          ),
        ],
      ),
    );

    return _SwipeToReply(
      onReply: onReply,
      mine: mine,
      child: Padding(
        padding: EdgeInsets.only(
          top: 3,
          bottom: 3,
          left: mine ? 40 : 0,
          right: mine ? 0 : 40,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: mine
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          children: [
            if (!mine && showAvatar)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Avatar(imageUrl: otherImage, size: 26, name: otherName),
              )
            else if (!mine)
              const SizedBox(width: 32),
            Flexible(
              child: Column(
                crossAxisAlignment: mine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onLongPress: onLongPress,
                    onTap: onRetry,
                    child: bubble,
                  ),
                  if (message.status == 'failed')
                    Padding(
                      padding: const EdgeInsets.only(top: 3, right: 2),
                      child: Text(
                        'Not sent · tap to retry',
                        style: TextStyle(
                          fontSize: 9,
                          color: AppColors.accent.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                  if (message.reactions.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Column(
                        crossAxisAlignment: mine
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            onTap: onTapReactions,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.card,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.border(0.1),
                                ),
                              ),
                              child: Text(
                                message.reactions
                                    .map((reaction) => reaction.emoji)
                                    .toSet()
                                    .join(' '),
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Text(
                              message.reactions
                                  .map(
                                    (reaction) =>
                                        '${reaction.userId == myUserId ? 'You' : (reaction.username ?? otherName)} reacted ${reaction.emoji}',
                                  )
                                  .join(', '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 8.5,
                                color: Colors.white.withValues(alpha: 0.45),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lets a bubble be pulled sideways to reply to it. The bubble follows the
/// finger a little and a reply hint fades in behind it; releasing past the
/// threshold opens the reply banner for that exact message.
class _SwipeToReply extends StatefulWidget {
  const _SwipeToReply({required this.child, required this.mine, this.onReply});

  final Widget child;
  final bool mine;
  final VoidCallback? onReply;

  @override
  State<_SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<_SwipeToReply> {
  static const double _maxDrag = 78;
  static const double _threshold = 46;

  double _dx = 0;

  void _reset() {
    if (_dx != 0) setState(() => _dx = 0);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onReply == null) return widget.child;

    final progress = (_dx.abs() / _threshold).clamp(0.0, 1.0);

    return GestureDetector(
      onHorizontalDragUpdate: (details) {
        setState(() {
          _dx = (_dx + details.delta.dx).clamp(-_maxDrag, _maxDrag);
        });
      },
      onHorizontalDragEnd: (_) {
        if (_dx.abs() >= _threshold) widget.onReply?.call();
        _reset();
      },
      onHorizontalDragCancel: _reset,
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: widget.mine
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: Opacity(
                opacity: progress,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: AppColors.pink.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.reply_rounded,
                    size: 16,
                    color: AppColors.pink,
                  ),
                ),
              ),
            ),
          ),
          Transform.translate(offset: Offset(_dx, 0), child: widget.child),
        ],
      ),
    );
  }
}
