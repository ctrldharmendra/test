import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/app_toast.dart';
import '../../data/models/user_models.dart';
import '../../data/repositories/notification_repository.dart';
import '../auth/auth_controller.dart';

/// Settings screen state. Every switch talks to the same endpoints the web
/// settings page uses, so the app and the site never disagree.
class SettingsController extends GetxController {
  SettingsController(this._settings, this._auth);

  final SettingsRepository _settings;
  final AuthController _auth;

  final RxBool loading = true.obs;
  final RxBool saving = false.obs;
  final RxBool profileViewNotify = false.obs;
  final RxBool lastSeenVisible = true.obs;
  final Rxn<PrivacySettings> privacy = Rxn<PrivacySettings>();

  SessionUser? get session => _auth.user.value;

  /// Convenience view of the privacy flags (defaults while loading).
  PrivacySettings get flags => privacy.value ?? const PrivacySettings();

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    loading.value = true;
    try {
      final results = await Future.wait([
        _settings.profileViewNotify().catchError((_) => false),
        _settings.lastSeenVisible().catchError((_) => true),
        _settings.privacy(),
      ]);
      profileViewNotify.value = results[0] as bool;
      lastSeenVisible.value = results[1] as bool;
      privacy.value = results[2] as PrivacySettings;
    } catch (_) {
      privacy.value ??= const PrivacySettings();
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

  Future<void> toggleLastSeen() async {
    final previous = lastSeenVisible.value;
    final next = !previous;
    lastSeenVisible.value = next;
    try {
      lastSeenVisible.value = await _settings.setLastSeenVisible(next);
    } catch (error) {
      lastSeenVisible.value = previous;
      AppToast.error(
        error is ApiException ? error.message : 'Could not update the setting',
      );
    }
  }

  /// Optimistically flips a privacy flag and saves the whole block.
  Future<void> updatePrivacy(PrivacySettings next) async {
    if (saving.value) return;
    final previous = privacy.value ?? const PrivacySettings();
    privacy.value = next;
    saving.value = true;
    try {
      privacy.value = await _settings.savePrivacy(next);
    } catch (error) {
      privacy.value = previous;
      AppToast.error(
        error is ApiException ? error.message : 'Could not save the setting',
      );
    } finally {
      saving.value = false;
    }
  }

  Future<void> logout() => _auth.logout();
}
