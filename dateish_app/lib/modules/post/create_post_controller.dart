import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/image_compressor.dart';
import '../../core/widgets/app_busy.dart';
import '../../data/models/post_models.dart';
import '../../data/repositories/feed_repository.dart';

class CreatePostController extends GetxController {
  CreatePostController(this._repo);

  final FeedRepository _repo;
  final ImagePicker _picker = ImagePicker();

  final Rxn<XFile> image = Rxn<XFile>();
  final RxString caption = ''.obs;
  final RxString captionError = ''.obs;
  final RxBool submitting = false.obs;

  Future<void> pickImage(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 100,
      maxWidth: 2400,
      maxHeight: 2400,
    );
    if (picked == null) return;

    // Whatever was picked (a 6 MB PNG, a 4 MB JPEG) is stored as a WebP under
    // 300 KB before it ever goes to the server.
    final compressed = await AppBusy.run(
      () => ImageCompressor.compress(picked.path),
      message: 'Optimizing photo…',
    );
    if (isClosed) return;

    image.value = compressed == null
        ? picked
        : XFile(
            compressed.path,
            name: compressed.fileName,
            mimeType: compressed.mimeType,
          );
  }

  void clearImage() => image.value = null;

  /// Clears the draft so the next post starts blank (the controller outlives
  /// the page).
  void reset() {
    image.value = null;
    caption.value = '';
    captionError.value = '';
  }

  void setCaption(String value) {
    caption.value = value;
    if (captionError.value.isNotEmpty) captionError.value = '';
  }

  bool _validate() {
    if (image.value == null && caption.value.trim().isEmpty) {
      captionError.value = 'Add a photo or write a caption';
      return false;
    }
    return true;
  }

  Future<Post?> submit() async {
    if (submitting.value || !_validate()) return null;

    submitting.value = true;
    try {
      final picked = image.value;
      final post = await _repo.createPost(
        imagePath: picked?.path ?? '',
        imageName: picked?.name ?? '',
        caption: caption.value.trim(),
        mimeType: picked?.mimeType,
      );
      return post;
    } on ApiException catch (exception) {
      captionError.value = exception.message;
      return null;
    } catch (_) {
      captionError.value = 'Failed to create post';
      return null;
    } finally {
      submitting.value = false;
    }
  }
}
