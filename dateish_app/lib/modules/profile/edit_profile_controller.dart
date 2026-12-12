import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/app_toast.dart';
import '../../core/utils/image_compressor.dart';
import '../../core/widgets/app_busy.dart';
import '../../data/repositories/discover_repository.dart';
import '../auth/auth_controller.dart';

/// PATCH /api/profile — same rules as the web edit page (letters-only full
/// name, and a username can only change once every 30 days).
class EditProfileController extends GetxController {
  EditProfileController(this._repo, this._auth);

  final DiscoverRepository _repo;
  final AuthController _auth;
  final ImagePicker _picker = ImagePicker();

  final RxBool saving = false.obs;
  final RxString imagePath = ''.obs;
  final RxString imageName = ''.obs;
  final RxString imageMimeType = ''.obs;

  String get fullName => _auth.user.value?.fullName ?? '';
  String get username => _auth.user.value?.username ?? '';
  String get gender => _auth.user.value?.gender ?? 'Male';
  String get currentImage => _auth.user.value?.image ?? '';

  Future<void> pickImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 100,
      maxWidth: 2000,
      maxHeight: 2000,
    );
    if (picked == null) return;

    // A display picture is stored as a WebP under 300 KB, at most 1080px on
    // the longest side.
    final compressed = await AppBusy.run(
      () => ImageCompressor.compress(
        picked.path,
        maxDimension: 1080,
      ),
      message: 'Optimizing photo…',
    );
    if (isClosed) return;

    imagePath.value = compressed?.path ?? picked.path;
    imageName.value = compressed?.fileName ?? picked.name;
    imageMimeType.value = compressed?.mimeType ?? picked.mimeType ?? '';
  }

  Future<bool> save({
    required String fullName,
    required String username,
    required String gender,
  }) async {
    if (saving.value) return false;

    if (fullName.trim().isEmpty ||
        username.trim().isEmpty ||
        gender.trim().isEmpty) {
      AppToast.error('Name, username and gender are required');
      return false;
    }

    saving.value = true;
    try {
      await _repo.updateProfile(
        fullName: fullName,
        username: username,
        gender: gender,
        imagePath: imagePath.value,
        imageName: imageName.value.isEmpty ? null : imageName.value,
        imageMimeType:
            imageMimeType.value.isEmpty ? null : imageMimeType.value,
      );
      await _auth.refreshSession();
      AppToast.success('Profile updated');
      return true;
    } on ApiException catch (exception) {
      AppToast.error(exception.message);
      return false;
    } catch (_) {
      AppToast.error('Could not update your profile');
      return false;
    } finally {
      saving.value = false;
    }
  }
}
