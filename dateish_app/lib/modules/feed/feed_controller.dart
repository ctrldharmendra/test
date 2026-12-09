import 'dart:async';

import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/utils/app_toast.dart';
import '../../data/models/json_utils.dart';
import '../../data/models/post_models.dart';
import '../../data/repositories/feed_repository.dart';

class FeedController extends GetxController {
  FeedController(this._repo, this._socket);

  final FeedRepository _repo;
  final SocketService _socket;

  final RxList<Post> posts = <Post>[].obs;
  final RxString nextCursor = ''.obs;
  final RxBool hasMore = true.obs;
  final RxBool loading = true.obs;
  final RxBool loadingMore = false.obs;
  final RxString error = ''.obs;

  StreamSubscription<Map<String, dynamic>>? _likeSub;

  @override
  void onInit() {
    super.onInit();
    fetch();
    // The backend broadcasts like counts to everyone (FeedPost on the web).
    _likeSub = _socket.on('post:like-updated').listen((event) {
      final likedPost = event['likedPost'];
      if (likedPost is! Map) return;
      final postId = asInt(asMap(likedPost)['id']);
      final likeCount = asInt(asMap(likedPost)['likeCount']);
      final position = posts.indexWhere((post) => post.id == postId);
      if (position == -1) return;
      posts[position] = posts[position].copyWith(likeCount: likeCount);
    });
  }

  @override
  void onClose() {
    _likeSub?.cancel();
    super.onClose();
  }

  Future<void> fetch({bool silent = false}) async {
    if (!silent) loading.value = true;
    error.value = '';
    try {
      final page = await _repo.posts();
      posts.assignAll(page.posts);
      nextCursor.value = page.nextCursor ?? '';
      hasMore.value = page.hasMore;
    } on ApiException catch (exception) {
      error.value = exception.message;
    } catch (_) {
      error.value = 'Failed to load posts';
    } finally {
      loading.value = false;
    }
  }

  Future<void> loadMore() async {
    if (loadingMore.value || !hasMore.value || nextCursor.value.isEmpty) return;

    loadingMore.value = true;
    try {
      final page = await _repo.posts(cursor: nextCursor.value);
      final existing = posts.map((post) => post.id).toSet();
      posts.addAll(page.posts.where((post) => !existing.contains(post.id)));
      nextCursor.value = page.nextCursor ?? '';
      hasMore.value = page.hasMore;
    } on ApiException catch (exception) {
      AppToast.error(exception.message);
    } catch (_) {
      AppToast.error('Could not load more posts');
    } finally {
      loadingMore.value = false;
    }
  }

  /// Optimistic like toggle with rollback, like the web FeedPost.
  Future<void> toggleLike(Post post) async {
    final oldLiked = post.likedByMe;
    final oldCount = post.likeCount;
    final newLiked = !oldLiked;
    final newCount = oldLiked ? (oldCount - 1).clamp(0, 1 << 30) : oldCount + 1;

    _patch(post.id, (current) => current.copyWith(
          likedByMe: newLiked,
          likeCount: newCount,
        ));

    try {
      final result = await _repo.toggleLike(post.id);
      _patch(post.id, (current) => current.copyWith(
            likedByMe: result.liked,
            likeCount: result.likeCount,
          ));
    } catch (_) {
      _patch(post.id, (current) => current.copyWith(
            likedByMe: oldLiked,
            likeCount: oldCount,
          ));
      AppToast.error('Could not update the like');
    }
  }

  void _patch(int postId, Post Function(Post current) update) {
    final position = posts.indexWhere((post) => post.id == postId);
    if (position == -1) return;
    posts[position] = update(posts[position]);
  }
}
