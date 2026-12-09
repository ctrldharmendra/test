import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/session_store.dart';
import '../models/json_utils.dart';
import '../models/user_models.dart';

/// Auth endpoints of the existing backend.
class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  /// POST /api/auth/login — the response sets `accessToken`/`refreshToken`
  /// cookies which [ApiClient] persists for every later request.
  Future<SessionUser> login({
    required String email,
    required String password,
  }) async {
    final data = await _api.post(
      '/api/auth/login',
      body: {'email': email.trim(), 'password': password},
    );

    final user = data['user'];
    if (data['success'] != true || user is! Map) {
      throw ApiException(asString(data['message'], 'Invalid email or password'));
    }

    final parsed = SessionUser.fromJson(asMap(user));
    await SessionStore.setUserId(parsed.id);
    return parsed;
  }

  /// GET /api/auth/authme — restores the session from the stored cookie.
  Future<SessionUser?> me() async {
    final data = await _api.get('/api/auth/authme');
    final payload = asMap(data['data']);
    final user = payload['user'];
    if (user is! Map) return null;

    final parsed = SessionUser.fromJson(asMap(user));
    await SessionStore.setUserId(parsed.id);
    return parsed;
  }

  Future<void> logout() async {
    try {
      await _api.post('/api/auth/logout');
    } finally {
      await SessionStore.clear();
    }
  }

  /// POST /api/auth/register — multipart because of the profile photo.
  Future<void> register({
    required String email,
    required String password,
    required String fullname,
    required String username,
    required String dob,
    required String gender,
    required String locationSource,
    required String displayName,
    required double latitude,
    required double longitude,
    required String profileImagePath,
    required String profileImageName,
    String? profileImageMimeType,
  }) async {
    await _api.uploadFile(
      path: '/api/auth/register',
      field: 'dp',
      filePath: profileImagePath,
      fileName: profileImageName,
      mimeType: profileImageMimeType,
      extra: {
        'email': email.trim(),
        'password': password,
        'fullname': fullname.trim(),
        'username': username.trim(),
        'dob': dob,
        'gender': gender,
        'location_source': locationSource,
        'display_name': displayName,
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
      },
    );
  }

  /// POST /api/auth/google — verifies the Google ID token on the backend.
  ///
  /// Returns `isNewUser == true` with a `pendingSignupToken` + `prefill` for
  /// accounts that still need a profile, otherwise the session is established.
  Future<GoogleAuthResult> googleSignIn(String idToken) async {
    final data = await _api.post(
      '/api/auth/google',
      body: {'credential': idToken},
    );

    if (data['success'] != true) {
      throw ApiException(asString(data['message'], 'Google sign-in failed'));
    }

    final isNewUser = asBool(data['isNewUser']);
    if (!isNewUser) {
      final user = asMap(data['user']);
      final id = asInt(user['id']);
      if (id != 0) await SessionStore.setUserId(id);
      return GoogleAuthResult.existing(userId: id);
    }

    return GoogleAuthResult.newUser(
      pendingSignupToken: asString(data['pendingSignupToken']),
      prefill: asMap(data['prefill']),
    );
  }

  /// POST /api/auth/google/complete
  Future<void> completeGoogleSignup({
    required String pendingSignupToken,
    required String username,
    required String gender,
    required String dob,
    required String locationSource,
    required String displayName,
    required double latitude,
    required double longitude,
  }) async {
    final data = await _api.post(
      '/api/auth/google/complete',
      body: {
        'pendingSignupToken': pendingSignupToken,
        'username': username.trim(),
        'gender': gender,
        'dob': dob,
        'location_source': locationSource,
        'display_name': displayName,
        'latitude': latitude,
        'longitude': longitude,
      },
    );

    if (data['success'] != true) {
      throw ApiException(asString(data['message'], 'Failed to complete signup'));
    }
  }

  /// GET /api/istaken/username — `taken: true` means it is already used.
  Future<bool> isUsernameTaken(String username) async {
    final data = await _api.get(
      '/api/istaken/username',
      query: {'username': username},
    );
    return asBool(data['taken']);
  }

  /// GET /api/istaken/email
  Future<bool> isEmailTaken(String email) async {
    final data = await _api.get(
      '/api/istaken/email',
      query: {'email': email},
    );
    return asBool(data['taken']);
  }

  /// The backend exposes the web OAuth client id on GET /api/auth/google, which
  /// is exactly the audience it verifies ID tokens against.
  Future<String?> googleServerClientId() async {
    if (AppConfig.googleServerClientId != null) {
      return AppConfig.googleServerClientId;
    }
    try {
      final data = await _api.get('/api/auth/google');
      final code = asStringOrNull(data['code']);
      if (code != null) {
        AppConfig.googleServerClientId = code;
      }
      return code;
    } catch (_) {
      return null;
    }
  }
}

class GoogleAuthResult {
  const GoogleAuthResult({
    required this.isNewUser,
    this.userId,
    this.pendingSignupToken,
    this.prefill = const {},
  });

  const GoogleAuthResult.existing({required int userId})
      : this(isNewUser: false, userId: userId);

  const GoogleAuthResult.newUser({
    required String pendingSignupToken,
    required Map<String, dynamic> prefill,
  }) : this(
          isNewUser: true,
          pendingSignupToken: pendingSignupToken,
          prefill: prefill,
        );

  final bool isNewUser;
  final int? userId;
  final String? pendingSignupToken;
  final Map<String, dynamic> prefill;
}
