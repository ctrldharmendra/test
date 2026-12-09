import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/app_toast.dart';
import '../../data/models/user_models.dart';
import '../../data/repositories/notification_repository.dart';
import '../auth/auth_controller.dart';

class SettingsController extends GetxController {
  SettingsController(this._settings, this._auth);

  final SettingsRepository _settings;
  final AuthController _auth;

  final RxBool loading = true.obs;
  final RxBool profileViewNotify = false.obs;

  final RxBool hideDistance = false.obs;
  final RxBool showOnlineStatus = true.obs;
  final RxBool allowMessages = true.obs;
  final RxBool messageRequests = true.obs;
  final RxBool notifications = true.obs;
  final RxBool likeNotifications = true.obs;
  final RxBool profileVisibility = true.obs;
  final RxBool showEmail = false.obs;
  final RxBool locationAccess = true.obs;

  SessionUser? get session => _auth.user.value;

  @override
  void onInit() {
    super.onInit();
    loadProfileViewNotify();
  }

  Future<void> loadProfileViewNotify() async {
    loading.value = true;
    try {
      profileViewNotify.value = await _settings.profileViewNotify();
    } catch (_) {
      profileViewNotify.value = false;
    } finally {
      loading.value = false;
    }
  }

  Future<void> toggleProfileViewNotify() async {
    final previous = profileViewNotify.value;
    profileViewNotify.value = !previous;
    try {
      final success = await _settings.toggleProfileViewNotify();
      if (!success) {
        profileViewNotify.value = previous;
        AppToast.error('Could not update the setting');
        return;
      }
      AppToast.success('Applied successfully');
    } on ApiException catch (exception) {
      profileViewNotify.value = previous;
      AppToast.error(exception.message);
    } catch (_) {
      profileViewNotify.value = previous;
      AppToast.error('Could not update the setting');
    }
  }

  Future<void> logout() => _auth.logout();
}
