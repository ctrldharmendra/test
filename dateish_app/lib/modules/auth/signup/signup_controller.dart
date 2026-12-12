import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/utils/app_date.dart';
import '../../../core/utils/app_toast.dart';
import '../../../core/utils/image_compressor.dart';
import '../../../core/widgets/app_busy.dart';
import '../../../data/models/notification_model.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/notification_repository.dart'
    show LocationRepository;
import '../../auth/auth_controller.dart';

/// Availability state of the username / email fields.
enum FieldCheck { idle, checking, taken, available }

/// Shared state for the credential signup and the Google signup completion.
class SignupController extends GetxController {
  SignupController(this._authRepo, this._locationRepo);

  final AuthRepository _authRepo;
  final LocationRepository _locationRepo;
  final AuthController _auth = Get.find<AuthController>();

  final ImagePicker _picker = ImagePicker();

  final RxInt step = 1.obs;
  final RxString gender = ''.obs;
  final Rxn<DateTime> dob = Rxn<DateTime>();

  final Rxn<XFile> profileImage = Rxn<XFile>();

  final Rx<FieldCheck> usernameCheck = FieldCheck.idle.obs;
  final Rx<FieldCheck> emailCheck = FieldCheck.idle.obs;

  /// Registration request currently in flight.
  bool get isLoading => _auth.loading.value;

  final Rxn<PickedLocation> location = Rxn<PickedLocation>();
  final RxList<LocationResult> searchResults = <LocationResult>[].obs;
  final RxBool searching = false.obs;
  final RxBool locating = false.obs;
  final RxString searchQuery = ''.obs;

  Timer? _usernameTimer;
  Timer? _emailTimer;
  Timer? _searchTimer;

  /// Set by the page when the Google flow is used.
  String pendingSignupToken = '';
  Map<String, dynamic> googlePrefill = const {};

  @override
  void onClose() {
    _usernameTimer?.cancel();
    _emailTimer?.cancel();
    _searchTimer?.cancel();
    super.onClose();
  }

  // ---------------------------------------------------------------- photo ----

  Future<void> pickProfileImage() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 100,
      );
      if (file == null) return;

      // Signup photos are stored as a WebP under 300 KB too.
      final compressed = await AppBusy.run(
        () => ImageCompressor.compress(file.path, maxDimension: 1080),
        message: 'Optimizing photo…',
      );
      if (isClosed) return;

      profileImage.value = compressed == null
          ? file
          : XFile(
              compressed.path,
              name: compressed.fileName,
              mimeType: compressed.mimeType,
            );
    } catch (error) {
      AppToast.error('Could not open the gallery');
    }
  }

  // ------------------------------------------------------- availability -----

  void onUsernameChanged(String value) {
    usernameCheck.value = FieldCheck.idle;
    _usernameTimer?.cancel();
    if (value.trim().length < 3) return;

    usernameCheck.value = FieldCheck.checking;
    _usernameTimer = Timer(const Duration(milliseconds: 900), () async {
      try {
        final taken = await _authRepo.isUsernameTaken(value.trim());
        usernameCheck.value =
            taken ? FieldCheck.taken : FieldCheck.available;
      } catch (_) {
        usernameCheck.value = FieldCheck.idle;
      }
    });
  }

  void onEmailChanged(String value) {
    emailCheck.value = FieldCheck.idle;
    _emailTimer?.cancel();
    if (value.trim().length < 3) return;

    emailCheck.value = FieldCheck.checking;
    _emailTimer = Timer(const Duration(milliseconds: 900), () async {
      try {
        final taken = await _authRepo.isEmailTaken(value.trim());
        emailCheck.value = taken ? FieldCheck.taken : FieldCheck.available;
      } catch (_) {
        emailCheck.value = FieldCheck.idle;
      }
    });
  }

  bool get hasBlockingIssue =>
      usernameCheck.value == FieldCheck.taken ||
      emailCheck.value == FieldCheck.taken;

  /// Mirrors the web's step-1 validation.
  String? validateStepOne({
    required String username,
    required String fullname,
    required String email,
    required String password,
  }) {
    if (profileImage.value == null) return 'Please upload a profile image';
    if (username.trim().length < 3) return 'Username needs at least 3 characters';
    if (fullname.trim().isEmpty) return 'Please enter your full name';
    if (!email.contains('@')) return 'Please enter a valid email';
    if (gender.value.isEmpty) return 'Please select your gender';
    if (dob.value == null) return 'Please enter your date of birth';
    if (password.length < 8) {
      return 'Please enter a password with at least 8 characters';
    }

    final ageError = validateAge(dob.value);
    if (ageError != null) return ageError;

    if (hasBlockingIssue) return 'Username or email is already taken';
    return null;
  }

  /// Centralized age rule: only people 17 or older may register.
  static String? validateAge(DateTime? dob, {int minimumAge = 17}) {
    if (dob == null) return 'Please enter your date of birth';
    final today = DateTime.now();
    final cutoff = DateTime(today.year - minimumAge, today.month, today.day);
    if (dob.isAfter(cutoff)) {
      return 'You must be $minimumAge years old or older to register';
    }
    return null;
  }

  // ------------------------------------------------------------ location ----

  /// Returns an error message when the device location could not be resolved.
  Future<String?> useCurrentLocation() async {
    locating.value = true;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return 'Location services are turned off. Enable them or search your '
            'city manually.';
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return 'Location access denied. Please enable it in app settings.';
      }
      if (permission == LocationPermission.deniedForever) {
        return 'Location access is permanently denied. Enable it in app '
            'settings or search your city manually.';
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      var displayName = 'Current location';
      try {
        final resolved = await _locationRepo.reverse(
          position.latitude,
          position.longitude,
        );
        if (resolved != null && resolved.isNotEmpty) displayName = resolved;
      } catch (_) {}

      location.value = PickedLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        displayName: displayName,
        source: 'gps',
      );
      searchQuery.value = '';
      searchResults.clear();
      return null;
    } catch (_) {
      return 'Unable to get your location. Please search for it manually.';
    } finally {
      locating.value = false;
    }
  }

  void onSearchQueryChanged(String value) {
    searchQuery.value = value;
    searchResults.clear();
    _searchTimer?.cancel();

    if (value.trim().length < 3) {
      searching.value = false;
      return;
    }

    searching.value = true;
    _searchTimer = Timer(const Duration(milliseconds: 500), () async {
      try {
        final results = await _locationRepo.search(value);
        searchResults.assignAll(results);
      } catch (_) {
        AppToast.error('Location search failed');
      } finally {
        searching.value = false;
      }
    });
  }

  void selectLocation(LocationResult result) {
    location.value = PickedLocation(
      latitude: result.latitude,
      longitude: result.longitude,
      displayName: result.displayName,
      source: 'manual',
    );
    searchQuery.value = result.displayName;
    searchResults.clear();
  }

  // -------------------------------------------------------------- submit ----

  Future<bool> submit({
    required String email,
    required String password,
    required String fullname,
    required String username,
  }) async {
    final picked = location.value;
    if (picked == null) {
      AppToast.error('Please set your location before continuing');
      return false;
    }

    final file = profileImage.value;
    if (file == null) {
      AppToast.error('Please upload a profile image');
      return false;
    }

    return _auth.register(
      email: email,
      password: password,
      fullname: fullname,
      username: username,
      dob: AppDate.apiDate(dob.value!),
      gender: gender.value,
      location: picked,
      profileImagePath: file.path,
      profileImageName: file.name,
      profileImageMimeType: file.mimeType ?? _guessMime(file.name),
    );
  }

  Future<bool> submitGoogle({
    required String username,
    required String genderValue,
    required DateTime dateOfBirth,
  }) async {
    final picked = location.value;
    if (picked == null) {
      AppToast.error('Please set your location');
      return false;
    }

    final ageError = validateAge(dateOfBirth);
    if (ageError != null) {
      AppToast.error(ageError);
      return false;
    }

    return _auth.completeGoogleSignup(
      pendingSignupToken: pendingSignupToken,
      username: username,
      gender: genderValue,
      dob: AppDate.apiDate(dateOfBirth),
      location: picked,
    );
  }

  String? _guessMime(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }
}
