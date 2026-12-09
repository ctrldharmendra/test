import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/session_store.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/utils/app_toast.dart';
import '../../core/utils/session_reset.dart';
import '../../data/models/notification_model.dart';
import '../../data/models/user_models.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../routes/app_routes.dart';

/// Owns the logged-in session for the whole app.
///
/// The backend keeps the session in cookies, so "logged in" simply means those
/// cookies exist and `/api/auth/authme` returns a user for them.
class AuthController extends GetxController {
  AuthController(this._repository, this._socket, this._notifications);

  final AuthRepository _repository;
  final SocketService _socket;
  final NotificationRepository _notifications;

  final Rxn<SessionUser> user = Rxn<SessionUser>();
  final RxBool loading = false.obs;
  final RxBool booting = true.obs;
  final RxBool googleLoading = false.obs;

  bool _googleInitialized = false;

  int? get userId => user.value?.id;
  bool get isLoggedIn => user.value != null;
  SessionUser? get session => user.value;

  /// Restores a persisted cookie session on cold start.
  Future<void> bootstrap() async {
    booting.value = true;
    try {
      if (SessionStore.hasSession) {
        final restored = await _repository.me();
        if (restored != null) {
          _setUser(restored);
        } else {
          await SessionStore.clear();
        }
      }
    } catch (_) {
      // Offline start with a stale cookie: fall back to the login screen.
      await SessionStore.clear();
    } finally {
      booting.value = false;
    }
  }

  Future<bool> login({required String email, required String password}) async {
    if (email.trim().isEmpty || password.isEmpty) {
      AppToast.error('Email and password are required');
      return false;
    }

    loading.value = true;
    try {
      final session = await _repository.login(email: email, password: password);
      clearSessionControllers();
      _setUser(session);
      AppToast.success('Login successful');
      Get.offAllNamed(AppRoutes.explore);
      return true;
    } on ApiException catch (error) {
      AppToast.error(error.message);
      return false;
    } catch (error) {
      AppToast.error('Something went wrong. Please try again.');
      return false;
    } finally {
      loading.value = false;
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    required String fullname,
    required String username,
    required String dob,
    required String gender,
    required PickedLocation location,
    required String profileImagePath,
    required String profileImageName,
    String? profileImageMimeType,
  }) async {
    loading.value = true;
    try {
      await _repository.register(
        email: email,
        password: password,
        fullname: fullname,
        username: username,
        dob: dob,
        gender: gender,
        locationSource: location.source,
        displayName: location.displayName,
        latitude: location.latitude,
        longitude: location.longitude,
        profileImagePath: profileImagePath,
        profileImageName: profileImageName,
        profileImageMimeType: profileImageMimeType,
      );
      AppToast.success('Account created successfully');
      return true;
    } on ApiException catch (error) {
      AppToast.error(error.message);
      return false;
    } catch (error) {
      AppToast.error('$error');
      return false;
    } finally {
      loading.value = false;
    }
  }

  /// Google flow: returns null when the sheet was dismissed, otherwise tells the
  /// caller whether it logged in or needs the profile-completion screen.
  Future<GoogleAuthResult?> signInWithGoogle() async {
    googleLoading.value = true;
    try {
      final serverClientId = await _repository.googleServerClientId();
      if (serverClientId == null || serverClientId.isEmpty) {
        throw ApiException(
          'Google Sign-In is not configured on the server (missing client id).',
        );
      }

      if (!_googleInitialized) {
        await GoogleSignIn.instance.initialize(serverClientId: serverClientId);
        _googleInitialized = true;
      }

      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw ApiException(
          'Google did not return an ID token. Register an Android OAuth '
          'client (package com.dateish.dateish_app + this build\'s SHA-1) in '
          'Google Cloud Console, then try again.',
        );
      }

      final result = await _repository.googleSignIn(idToken);
      if (!result.isNewUser) {
        final restored = await _repository.me();
        if (restored != null) {
          clearSessionControllers();
          _setUser(restored);
          AppToast.success('Logged in successfully');
          Get.offAllNamed(AppRoutes.explore);
        }
      }
      return result;
    } on GoogleSignInException catch (error) {
      final description = error.description ?? '';
      final lower = description.toLowerCase();
      // A plain user cancellation is silent; an "account reauth failed"
      // (error 16) or a "developer console is not set up correctly" (28444)
      // is a configuration problem, not a cancellation, so surface it.
      final isRealCancel = error.code == GoogleSignInExceptionCode.canceled &&
          !lower.contains('reauth') &&
          !lower.contains('developer console') &&
          !lower.contains('account reauth');
      if (isRealCancel) return null;

      final hint = description.isNotEmpty
          ? description
          : 'Google sign-in failed. Add this app\'s SHA-1 (package '
              'com.dateish.dateish_app) to an Android OAuth client in Google '
              'Cloud Console.';
      AppToast.error(hint);
      // Leave a breadcrumb in the debug console so the exact cause is visible
      // when running `flutter run`.
      // ignore: avoid_print
      print('[google-sign-in] code=${error.code} desc="$description"');
      return null;
    } on ApiException catch (error) {
      AppToast.error(error.message);
      return null;
    } catch (error) {
      AppToast.error('Something went wrong');
      return null;
    } finally {
      googleLoading.value = false;
    }
  }

  Future<bool> completeGoogleSignup({
    required String pendingSignupToken,
    required String username,
    required String gender,
    required String dob,
    required PickedLocation location,
  }) async {
    loading.value = true;
    try {
      await _repository.completeGoogleSignup(
        pendingSignupToken: pendingSignupToken,
        username: username,
        gender: gender,
        dob: dob,
        locationSource: location.source,
        displayName: location.displayName,
        latitude: location.latitude,
        longitude: location.longitude,
      );

      final restored = await _repository.me();
      if (restored != null) {
        _setUser(restored);
        AppToast.success('Account created successfully');
        Get.offAllNamed(AppRoutes.explore);
        return true;
      }

      AppToast.success('Account created, please log in');
      Get.offAllNamed(AppRoutes.login);
      return true;
    } on ApiException catch (error) {
      AppToast.error(error.message);
      return false;
    } catch (error) {
      AppToast.error('$error');
      return false;
    } finally {
      loading.value = false;
    }
  }

  Future<void> logout() async {
    try {
      await _repository.logout();
    } catch (_) {
      await SessionStore.clear();
    }
    await _socket.stop();
    user.value = null;
    Get.offAllNamed(AppRoutes.login);
    clearSessionControllers();
  }

  /// Refresh the cached session (used after settings changes).
  Future<void> refreshSession() async {
    try {
      final restored = await _repository.me();
      if (restored != null) {
        user.value = restored;
      }
    } catch (_) {}
  }

  void _setUser(SessionUser session) {
    user.value = session;
    _socket.startSession(session.id);
    _syncNotificationBadge();
  }

  Future<void> _syncNotificationBadge() async {
    try {
      final rows = await _notifications.list();
      final unseen = rows.where((row) => !row.isSeen).length;
      _socket.unseenNotifications.value = unseen;
    } catch (_) {}
  }
}
