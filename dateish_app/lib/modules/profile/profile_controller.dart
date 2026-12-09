import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../data/models/post_models.dart';
import '../../data/models/user_models.dart';
import '../../data/repositories/discover_repository.dart';
import '../auth/auth_controller.dart';

/// Own profile (/profile on the web): details + paginated post grid.
class ProfileController extends GetxController {
  ProfileController(this._repo, this._auth);

  final DiscoverRepository _repo;
  final AuthController _auth;

  final Rxn<ProfileUser> profile = Rxn<ProfileUser>();
  final RxList<Post> posts = <Post>[].obs;
  final RxInt count = 0.obs;
  final RxInt page = 1.obs;
  final RxBool hasMore = false.obs;
  final RxBool loading = true.obs;
  final RxBool loadingMore = false.obs;
  final RxString error = ''.obs;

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
      final payload = await _repo.myProfile(page: 1);
      profile.value = payload.user;
      posts.assignAll(payload.posts);
      count.value = payload.count;
      page.value = payload.page;
      hasMore.value = payload.posts.length < payload.count;
    } on ApiException catch (exception) {
      error.value = exception.message;
    } catch (_) {
      error.value = 'Failed to load your profile';
    } finally {
      loading.value = false;
    }
  }

  Future<void> loadMore() async {
    if (loadingMore.value || !hasMore.value) return;

    loadingMore.value = true;
    try {
      final next = page.value + 1;
      final payload = await _repo.myProfile(page: next);
      final existing = posts.map((post) => post.id).toSet();
      posts.addAll(payload.posts.where((post) => !existing.contains(post.id)));
      page.value = payload.page;
      count.value = payload.count;
      hasMore.value = posts.length < payload.count;
    } catch (_) {
      // Keep the grid as-is; the next scroll retries.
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
      final result = await _repo.toggleDpLike(current.username);
      profile.value = profile.value?.copyWith(
        dpLikedByMe: result.liked,
        dpLikeCount: result.likeCount,
      );
    } catch (_) {
      profile.value = current;
    }
  }

  int get myId => _auth.user.value?.id ?? 0;
}
