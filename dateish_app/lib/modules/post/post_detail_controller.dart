import 'dart:async';

import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/utils/app_toast.dart';
import '../../data/models/json_utils.dart';
import '../../data/models/post_models.dart';
import '../../data/repositories/feed_repository.dart';

class PostDetailController extends GetxController {
  PostDetailController(this._repo, this._socket, this.postId);

  final FeedRepository _repo;
  final SocketService _socket;
  final int postId;

  final Rxn<Post> post = Rxn<Post>();
  final RxList<PostLiker> likers = <PostLiker>[].obs;
  final RxBool loading = true.obs;
  final RxString error = ''.obs;

  StreamSubscription<Map<String, dynamic>>? _likeSub;

  @override
  void onInit() {
    super.onInit();
    fetch();
    _likeSub = _socket.on('post:like-updated').listen((event) {
      final likedPost = asMap(event['likedPost']);
      if (asInt(likedPost['id']) != postId) return;
      final current = post.value;
      if (current == null) return;
      post.value = current.copyWith(likeCount: asInt(likedPost['likeCount']));
    });
  }

  @override
  void onClose() {
    _likeSub?.cancel();
    super.onClose();
  }

  Future<void> fetch() async {
    loading.value = true;
    error.value = '';
    try {
      final detail = await _repo.postById(postId);
      post.value = detail.post;
      likers.assignAll(detail.likers);
    } on ApiException catch (exception) {
      error.value = exception.message;
    } catch (_) {
      error.value = 'Failed to load post';
    } finally {
      loading.value = false;
    }
  }

  Future<void> toggleLike() async {
    final current = post.value;
    if (current == null) return;

    final oldLiked = current.likedByMe;
    final oldCount = current.likeCount;
    post.value = current.copyWith(
      likedByMe: !oldLiked,
      likeCount: oldLiked ? (oldCount - 1).clamp(0, 1 << 30) : oldCount + 1,
    );

    try {
      final result = await _repo.toggleLike(postId);
      post.value = post.value?.copyWith(
        likedByMe: result.liked,
        likeCount: result.likeCount,
      );
    } catch (_) {
      post.value = post.value?.copyWith(
        likedByMe: oldLiked,
        likeCount: oldCount,
      );
      AppToast.error('Could not update the like');
    }
  }
}
