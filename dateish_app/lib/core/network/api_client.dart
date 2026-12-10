import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart' hide FormData, MultipartFile, Response;

import '../../routes/app_routes.dart';
import '../config/app_config.dart';
import 'api_exception.dart';
import 'session_store.dart';

/// HTTP client for the existing Next.js backend.
///
/// Responsibilities:
///  * attaches the persisted auth cookies as a `Cookie` header (the backend
///    authenticates from cookies in `getUserFromToken()`),
///  * stores rotated/updated cookies returned by the server,
///  * converts every non-2xx response into an [ApiException] carrying the
///    backend's own message so screens can surface it verbatim.
class ApiClient {
  ApiClient() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 40),
        sendTimeout: const Duration(seconds: 60),
        responseType: ResponseType.json,
        // The app handles status codes explicitly so backend messages survive.
        validateStatus: (_) => true,
        headers: const {'Accept': 'application/json'},
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.baseUrl = AppConfig.baseUrl;
          final cookie = SessionStore.cookieHeader;
          if (cookie.isNotEmpty) {
            options.headers['Cookie'] = cookie;
          }
          handler.next(options);
        },
        onResponse: (response, handler) async {
          await SessionStore.captureCookies(
            response.headers.map['set-cookie'],
          );
          handler.next(response);
        },
      ),
    );

    if (kDebugMode) {
      _dio.interceptors.add(
        LogInterceptor(
          request: false,
          requestHeader: false,
          requestBody: false,
          responseHeader: false,
          responseBody: false,
          error: true,
          logPrint: (Object object) => debugPrint('[api] $object'),
        ),
      );
    }
  }

  late final Dio _dio;

  String get baseUrl => AppConfig.baseUrl;

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) =>
      _request(() => _dio.get(path, queryParameters: _clean(query)));

  Future<Map<String, dynamic>> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) =>
      _request(() => _dio.post(path, data: body, queryParameters: _clean(query)));

  Future<Map<String, dynamic>> patch(
    String path, {
    Object? body,
  }) =>
      _request(() => _dio.patch(path, data: body));

  Future<Map<String, dynamic>> put(
    String path, {
    Object? body,
  }) =>
      _request(() => _dio.put(path, data: body));

  Future<Map<String, dynamic>> delete(
    String path, {
    Object? body,
  }) =>
      _request(() => _dio.delete(path, data: body));

  Future<Map<String, dynamic>> postMultipart(
    String path,
    FormData formData,
  ) =>
      _request(
        () => _dio.post(
          path,
          data: formData,
          options: Options(contentType: 'multipart/form-data'),
        ),
      );

  Future<Map<String, dynamic>> patchMultipart(
    String path,
    FormData formData,
  ) =>
      _request(
        () => _dio.patch(
          path,
          data: formData,
          options: Options(contentType: 'multipart/form-data'),
        ),
      );

  /// Uploads a single picked file under [field] (used by signup, posts and
  /// message images — all of them take multipart/form-data on the backend).
  Future<Map<String, dynamic>> uploadFile({
    required String path,
    required String field,
    required String filePath,
    required String fileName,
    Map<String, String> extra = const {},
    String? mimeType,
  }) async {
    final formData = FormData();
    for (final entry in extra.entries) {
      formData.fields.add(MapEntry(entry.key, entry.value));
    }
    formData.files.add(
      MapEntry(
        field,
        await MultipartFile.fromFile(
          filePath,
          filename: fileName,
          contentType: mimeType == null ? null : DioMediaType.parse(mimeType),
        ),
      ),
    );
    return postMultipart(path, formData);
  }

  /// Same as [uploadFile] but from raw bytes (used by widget tests / pickers
  /// that hand us an in-memory buffer).
  Future<Map<String, dynamic>> uploadBytes({
    required String path,
    required String field,
    required Uint8List bytes,
    required String fileName,
    Map<String, String> extra = const {},
    String? mimeType,
  }) async {
    final formData = FormData();
    for (final entry in extra.entries) {
      formData.fields.add(MapEntry(entry.key, entry.value));
    }
    formData.files.add(
      MapEntry(
        field,
        MultipartFile.fromBytes(
          bytes,
          filename: fileName,
          contentType: mimeType == null ? null : DioMediaType.parse(mimeType),
        ),
      ),
    );
    return postMultipart(path, formData);
  }

  /// Resolves a backend-relative upload path into an absolute url.
  static String resolveMediaUrl(String? path) {
    if (path == null || path.trim().isEmpty) return '';
    final value = path.trim();
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    if (value.startsWith('/')) return '${AppConfig.baseUrl}$value';
    return '${AppConfig.baseUrl}/$value';
  }

  Map<String, dynamic>? _clean(Map<String, dynamic>? query) {
    if (query == null) return null;
    final cleaned = <String, dynamic>{};
    query.forEach((key, value) {
      if (value == null) return;
      if (value is String && value.isEmpty) return;
      cleaned[key] = value;
    });
    return cleaned;
  }

  Future<Map<String, dynamic>> _request(
    Future<Response<dynamic>> Function() send, {
    bool mayRefresh = true,
  }) async {
    late final Response<dynamic> response;
    try {
      response = await send();
    } on DioException catch (error) {
      throw ApiException(_networkMessage(error));
    }

    final data = response.data;
    final body = data is Map<String, dynamic>
        ? data
        : data is Map
            ? Map<String, dynamic>.from(data)
            : <String, dynamic>{};

    final status = response.statusCode ?? 500;
    final ok = status >= 200 && status < 300;

    if (!ok) {
      final message = (body['message'] ?? body['error'] ?? '').toString();
      if (kDebugMode) {
        debugPrint(
          '[api] ${response.requestOptions.method} ${response.requestOptions.path} -> $status',
        );
      }
      // The access token is short-lived (the session itself lasts 30 days), so
      // an expired token is renewed silently and the request is replayed once.
      if (status == 401 && mayRefresh && await _refreshSession()) {
        return _request(send, mayRefresh: false);
      }
      if (status == 401) await _handleUnauthorized();
      throw ApiException(
        message.isNotEmpty ? message : 'Request failed ($status)',
        statusCode: status,
      );
    }

    // Some legacy endpoints return a bare list (e.g. location search) — those
    // callers use [getList] instead.
    return body;
  }

  /// Shared in-flight refresh so parallel 401s trigger a single rotation.
  Future<bool>? _refreshing;

  Future<bool> _refreshSession() {
    final pending = _refreshing;
    if (pending != null) return pending;

    final future = _performRefresh();
    _refreshing = future;
    return future.whenComplete(() => _refreshing = null);
  }

  /// POST /api/auth/refresh — rotates the access + refresh cookies. Returns
  /// false when the refresh token is gone or expired (i.e. after 30 days).
  Future<bool> _performRefresh() async {
    final cookies = SessionStore.cookieHeader;
    if (!cookies.contains('refreshToken')) return false;

    try {
      final refreshClient = Dio(
        BaseOptions(
          baseUrl: AppConfig.baseUrl,
          validateStatus: (_) => true,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
          headers: {'Accept': 'application/json', 'Cookie': cookies},
        ),
      );

      final response = await refreshClient.post('/api/auth/refresh');
      await SessionStore.captureCookies(
        response.headers.map['set-cookie'],
      );

      final status = response.statusCode ?? 0;
      if (kDebugMode) {
        debugPrint('[api] POST /api/auth/refresh -> $status');
      }
      return status >= 200 && status < 300;
    } catch (_) {
      return false;
    }
  }

  /// Expired/missing session: drop the cookies and send the user to login, the
  /// same end state the web reaches when its refresh call fails.
  static bool _redirectingToLogin = false;

  Future<void> _handleUnauthorized() async {
    if (_redirectingToLogin || !SessionStore.hasSession) return;
    _redirectingToLogin = true;
    await SessionStore.clear();
    try {
      final route = Get.currentRoute;
      if (route != AppRoutes.splash && route != AppRoutes.login) {
        Get.offAllNamed(AppRoutes.login);
      }
    } finally {
      _redirectingToLogin = false;
    }
  }

  /// GET that expects a bare JSON array in the response.
  Future<List<Map<String, dynamic>>> getList(
    String path, {
    Map<String, dynamic>? query,
    bool mayRefresh = true,
  }) async {
    late final Response<dynamic> response;
    try {
      response = await _dio.get(path, queryParameters: _clean(query));
    } on DioException catch (error) {
      throw ApiException(_networkMessage(error));
    }

    final status = response.statusCode ?? 500;
    final data = response.data;

    if (status >= 200 && status < 300 && data is List) {
      return data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    if (status == 401 && mayRefresh && await _refreshSession()) {
      return getList(path, query: query, mayRefresh: false);
    }
    if (status == 401) await _handleUnauthorized();
    final body = data is Map ? Map<String, dynamic>.from(data) : null;
    throw ApiException(
      (body?['message'] ?? body?['error'] ?? 'Request failed ($status)')
          .toString(),
      statusCode: status,
    );
  }

  String _networkMessage(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Server took too long to respond. Please try again.';
      case DioExceptionType.connectionError:
        return 'Cannot reach ${AppConfig.baseUrl}. Check the server address.';
      case DioExceptionType.badCertificate:
        return 'Certificate rejected by the server.';
      case DioExceptionType.cancel:
        return 'Request cancelled.';
      case DioExceptionType.badResponse:
        final data = error.response?.data;
        if (data is Map && data['message'] != null) {
          return data['message'].toString();
        }
        return 'Request failed (${error.response?.statusCode ?? 'error'})';
      case DioExceptionType.unknown:
      case DioExceptionType.transformTimeout:
        return error.message ?? 'Network error. Please try again.';
    }
  }
}
