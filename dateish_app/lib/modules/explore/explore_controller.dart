import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/utils/app_toast.dart';
import '../../data/models/user_models.dart';
import '../../data/repositories/discover_repository.dart';

/// Explore filters (mirrors the Redux `stateSlice` filter fields).
class FiltersController extends GetxController {
  final RxString age = ''.obs;
  final RxString gender = ''.obs;
  final RxString distance = '50'.obs; // web default

  void reset() {
    age.value = '';
    gender.value = '';
    distance.value = '50';
  }
}

class ExploreController extends GetxController {
  ExploreController(this._repo, this._filters, this._socket);

  final DiscoverRepository _repo;
  final FiltersController _filters;
  final SocketService _socket;

  final RxList<ExploreUser> users = <ExploreUser>[].obs;
  final RxInt index = 0.obs;
  final RxBool loading = true.obs;
  final RxString error = ''.obs;
  final RxBool likeLoading = false.obs;

  ExploreUser? get currentUser =>
      users.isEmpty ? null : users[index.value.clamp(0, users.length - 1)];

  @override
  void onInit() {
    super.onInit();
    fetch();
    everAll([_filters.age, _filters.gender, _filters.distance], (_) => fetch());
  }

  bool isOnline(ExploreUser user) =>
      _socket.onlineUserIds.contains(user.id) || user.isOnline;

  Future<void> fetch() async {
    loading.value = true;
    error.value = '';
    try {
      final result = await _repo.explore(
        age: _filters.age.value,
        distance: _filters.distance.value,
        gender: _filters.gender.value,
      );
      users.assignAll(result);
      index.value = 0;
    } on ApiException catch (exception) {
      error.value = exception.message;
    } catch (_) {
      error.value = 'Something went wrong';
    } finally {
      loading.value = false;
    }
  }

  void next() {
    if (index.value < users.length - 1) index.value++;
  }

  void previous() {
    if (index.value > 0) index.value--;
  }

  Future<void> toggleLike() async {
    final user = currentUser;
    if (user == null || likeLoading.value) return;

    likeLoading.value = true;
    try {
      final result = await _repo.toggleDpLike(user.username);
      final position = users.indexWhere((item) => item.id == user.id);
      if (position != -1) {
        users[position] = users[position].copyWith(
          dpLikedByMe: result.liked,
          dpLikeCount: result.likeCount,
        );
      }
    } on ApiException catch (exception) {
      AppToast.error(exception.message);
    } catch (_) {
      AppToast.error('Could not update the like');
    } finally {
      likeLoading.value = false;
    }
  }
}
