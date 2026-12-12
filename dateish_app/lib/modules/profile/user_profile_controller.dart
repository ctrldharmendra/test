import 'dart:async';

import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/utils/app_toast.dart';
import '../../data/models/friend_models.dart';
import '../../data/models/json_utils.dart';
import '../../data/models/post_models.dart';
import '../../data/models/user_models.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/discover_repository.dart';
import '../../data/repositories/friend_repository.dart';
import '../../routes/app_routes.dart';

/// Someone else's profile (/user/[u] on the web).
class UserProfileController extends GetxController {
  UserProfileController(
    this._repo,
    this._chats,
    this._friends,
    this._socket,
    this.username,
    this.source,
    this.myId,
  );

  final DiscoverRepository _repo;
  final ChatRepository _chats;
  final FriendRepository _friends;
  final SocketService _socket;
  final String username;
  final String source;
  final int myId;

  final Rxn<ProfileUser> profile = Rxn<ProfileUser>();
  final RxList<Post> posts = <Post>[].obs;
  final RxInt count = 0.obs;
  final RxInt page = 1.obs;
  final RxBool hasMore = false.obs;
  final RxBool loading = true.obs;
  final RxBool loadingMore = false.obs;
  final RxString error = ''.obs;
  final RxBool openingChat = false.obs;
  final RxBool friendBusy = false.obs;
  final RxBool postsHidden = false.obs;
  final Rx<FriendshipState> friendship = const FriendshipState().obs;

  StreamSubscription<Map<String, dynamic>>? _respondedSub;

  @override
  void onInit() {
    super.onInit();

    // Accepted/removed elsewhere (notifications tab, other device) keeps this
    // page in sync without a manual refresh.
    _respondedSub = _socket.on('friend:responded').listen((event) {
      final current = friendship.value;
      if (current.friendshipId == null) return;
      if (asInt(event['friendshipId']) != current.friendshipId) return;

      final status = asString(event['status'], current.status);
      // Whoever answered cannot be the requester of this friendship.
      final iResponded = asInt(event['respondedBy']) == myId;

      friendship.value = FriendshipState(
        status: status,
        friendshipId: current.friendshipId,
        isRequester: !iResponded,
        reRequestAfter: asStringOrNull(event['reRequestAfter']),
        canReRequest: false,
        cooldownDays: asIntOrNull(event['cooldownDays']),
      );
      // The other side accepted: friend-only parts of this page just unlocked.
      if (status == 'accepted' && !iResponded) refresh();
    });

    refresh();
  }

  @override
  void onClose() {
    _respondedSub?.cancel();
    super.onClose();
  }

  @override
  Future<void> refresh() async {
    loading.value = true;
    error.value = '';
    try {
      final payload = await _repo.userProfile(username, source: source);
      profile.value = payload.user;
      posts.assignAll(payload.posts);
      count.value = payload.count;
      page.value = payload.page;
      hasMore.value = payload.posts.length < payload.count;
      friendship.value = payload.friendship;
      postsHidden.value = payload.postsHidden;
    } on ApiException catch (exception) {
      error.value = exception.message;
    } catch (_) {
      error.value = 'Failed to load this profile';
    } finally {
      loading.value = false;
    }
  }

  Future<void> loadMore() async {
    if (loadingMore.value || !hasMore.value) return;

    loadingMore.value = true;
    try {
      final next = page.value + 1;
      final payload = await _repo.userProfile(
        username,
        source: source,
        page: next,
      );
      final existing = posts.map((post) => post.id).toSet();
      posts.addAll(payload.posts.where((post) => !existing.contains(post.id)));
      page.value = payload.page;
      count.value = payload.count;
      hasMore.value = posts.length < payload.count;
    } catch (_) {
      // Retried on the next scroll.
    } finally {
      loadingMore.value = false;
    }
  }

  Future<void> toggleDpLike() async {
    final current = profile.value;
    if (current == null) return;

    final liked = !current.dpLikedByMe;
    profile.value = current.copyWith(
      dpLikedByMe: liked,
      dpLikeCount: liked ? current.dpLikeCount + 1 : current.dpLikeCount - 1,
    );

    try {
      final result = await _repo.toggleDpLike(username);
      profile.value = profile.value?.copyWith(
        dpLikedByMe: result.liked,
        dpLikeCount: result.likeCount,
      );
    } catch (_) {
      profile.value = current;
      AppToast.error('Could not update the like');
    }
  }

  // -------------------------------------------------------------- friendship

  Future<void> sendFriendRequest() async {
    final user = profile.value;
    if (user == null || friendBusy.value) return;

    friendBusy.value = true;
    try {
      final next = await _friends.request(user.id);
      friendship.value = FriendshipState(
        status: next.status,
        friendshipId: next.friendshipId ?? friendship.value.friendshipId,
        isRequester: true,
        reRequestAfter: next.reRequestAfter,
        canReRequest: next.canReRequest,
      );
      AppToast.success('Friend request sent');
    } on ApiException catch (exception) {
      AppToast.error(exception.message);
    } catch (_) {
      AppToast.error('Failed to send friend request');
    } finally {
      friendBusy.value = false;
    }
  }

  Future<void> cancelFriendRequest() async {
    final id = friendship.value.friendshipId;
    if (id == null || friendBusy.value) return;

    friendBusy.value = true;
    try {
      await _friends.remove(id);
      friendship.value = const FriendshipState();
      AppToast.success('Friend request cancelled');
    } on ApiException catch (exception) {
      AppToast.error(exception.message);
    } catch (_) {
      AppToast.error('Failed to cancel request');
    } finally {
      friendBusy.value = false;
    }
  }

  Future<void> respondFriendRequest({
    required String action,
    int cooldownDays = 7,
  }) async {
    final id = friendship.value.friendshipId;
    if (id == null || friendBusy.value) return;

    friendBusy.value = true;
    try {
      final next = await _friends.respond(
        friendshipId: id,
        action: action,
        cooldownDays: cooldownDays,
      );
      friendship.value = FriendshipState(
        status: next.status,
        friendshipId: id,
        // Only the addressee can respond.
        isRequester: false,
        reRequestAfter: next.reRequestAfter,
        canReRequest: next.canReRequest,
        cooldownDays: next.cooldownDays,
      );

      if (action == 'accept') {
        await refresh();
        AppToast.success('Friend request accepted');
      } else {
        AppToast.success(
          'Request rejected. They can ask again in $cooldownDays day${cooldownDays == 1 ? '' : 's'}',
        );
      }
    } on ApiException catch (exception) {
      AppToast.error(exception.message);
    } catch (_) {
      AppToast.error('Failed to respond');
    } finally {
      friendBusy.value = false;
    }
  }

  Future<void> messageUser() async {
    final user = profile.value;
    if (user == null || openingChat.value) return;

    if (user.isPrivate && !friendship.value.isAccepted) {
      AppToast.info(
        title: 'Private profile',
        message: 'Send a friend request to message ${user.username}.',
      );
      return;
    }

    openingChat.value = true;
    try {
      final conversationId = await _chats.createConversation(user.id);
      Get.toNamed(
        AppRoutes.chatRoom,
        arguments: {
          'conversationId': conversationId,
          'userId': user.id,
          'username': user.username,
          'fullName': user.fullName,
          'image': user.image,
          'lastSeenAt': user.lastSeenAt,
        },
      );
    } on ApiException catch (exception) {
      AppToast.error(exception.message);
    } catch (_) {
      AppToast.error('Could not start the chat');
    } finally {
      openingChat.value = false;
    }
  }
}
