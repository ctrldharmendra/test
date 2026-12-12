import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_busy.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/user_models.dart';
import '../../data/repositories/discover_repository.dart';
import '../auth/auth_controller.dart';
import 'chats_controller.dart';

/// "New message" sheet: search any user and open (or create) the conversation
/// with them, so the chats tab can start a chat like the web people search.
class NewChatSheet extends StatefulWidget {
  const NewChatSheet({super.key});

  static Future<void> show() {
    return showModalBottomSheet<void>(
      context: Get.context!,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const NewChatSheet(),
    );
  }

  @override
  State<NewChatSheet> createState() => _NewChatSheetState();
}

class _NewChatSheetState extends State<NewChatSheet> {
  final DiscoverRepository _discover = Get.find<DiscoverRepository>();
  final TextEditingController _search = TextEditingController();

  Timer? _debounce;
  List<SearchUser> _results = const [];
  bool _searching = false;
  String _error = '';
  String _submitted = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    final query = value.trim();
    if (query.length < 2) {
      setState(() {
        _results = const [];
        _searching = false;
        _error = '';
        _submitted = '';
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 320), () => _run(query));
  }

  Future<void> _run(String query) async {
    if (!mounted) return;
    setState(() {
      _searching = true;
      _error = '';
      _submitted = query;
    });
    try {
      final payload = await _discover.searchUsers(query, limit: 20);
      if (!mounted || _submitted != query) return;
      final myId = Get.find<AuthController>().user.value?.id ?? 0;
      setState(() {
        _results = payload.users
            .where((user) => user.id != myId)
            .toList(growable: false);
      });
    } on ApiException catch (exception) {
      if (!mounted) return;
      setState(() => _error = exception.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not search people');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _openChat(SearchUser user) async {
    final chats = Get.find<ChatsController>();
    // Show the spinner before the sheet closes so the tap is answered at once
    // (a private account takes a while to fail).
    AppBusy.show('Opening chat…');
    Navigator.of(context).pop();
    try {
      await chats.startConversation(
        userId: user.id,
        username: user.username,
        fullName: user.fullName,
        image: user.image,
      );
    } finally {
      AppBusy.hide();
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.72,
        decoration: const BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 6),
              child: Row(
                children: [
                  const Text(
                    'New message',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _search,
                autofocus: true,
                onChanged: _onChanged,
                textInputAction: TextInputAction.search,
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'Search people by name or @username',
                  hintStyle: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.32),
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    size: 20,
                    color: Colors.white.withValues(alpha: 0.4),
                  ),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () {
                            _search.clear();
                            _onChanged('');
                          },
                        ),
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
            const SizedBox(height: 10),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_search.text.trim().length < 2) {
      return const EmptyState(
        icon: Icons.person_search,
        title: 'Find someone to chat with',
        description: 'Type at least two characters of a name or username.',
      );
    }
    if (_searching && _results.isEmpty) {
      return const SearchSkeleton();
    }
    if (_error.isNotEmpty) {
      return ErrorState(message: _error);
    }
    if (_results.isEmpty) {
      return const EmptyState(
        icon: Icons.person_search,
        title: 'No people found',
        description: 'Try a different name or username.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: _results.length,
      separatorBuilder: (_, _) => Divider(
        height: 1,
        thickness: 1,
        color: AppColors.border(0.05),
        indent: 74,
      ),
      itemBuilder: (_, index) {
        final user = _results[index];
        final online = Get.find<SocketService>().onlineUserIds.contains(user.id) ||
            user.isOnline;

        return InkWell(
          onTap: () => _openChat(user),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                Avatar(
                  imageUrl: user.image,
                  size: 44,
                  name: user.fullName.isEmpty ? user.username : user.fullName,
                  online: online,
                  showOnlineDot: true,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.fullName.isEmpty ? user.username : user.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '@${user.username}',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chat_bubble_outline,
                  size: 17,
                  color: Colors.white.withValues(alpha: 0.4),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
