import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/app_toast.dart';
import '../../data/models/post_models.dart';
import '../../data/models/user_models.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/discover_repository.dart';
import '../../routes/app_routes.dart';

/// Someone else's profile (/user/[u] on the web).
class UserProfileController extends GetxController {
  UserProfileController(
    this._repo,
    this._chats,
    this.username,
    this.source,
  );

  final DiscoverRepository _repo;
  final ChatRepository _chats;
  final String username;
  final String source;

  final Rxn<ProfileUser> profile = Rxn<ProfileUser>();
  final RxList<Post> posts = <Post>[].obs;
  final RxInt count = 0.obs;
  final RxInt page = 1.obs;
  final RxBool hasMore = false.obs;
  final RxBool loading = true.obs;
  final RxBool loadingMore = false.obs;
  final RxString error = ''.obs;
  final RxBool openingChat = false.obs;

  @override
  void onInit() {
    super.onInit();
    refresh();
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

  Future<void> messageUser() async {
    final user = profile.value;
    if (user == null || openingChat.value) return;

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
