import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/user_models.dart';
import '../config/app_config.dart';

/// Persists the backend session.
///
/// The Next.js backend keeps auth in **httpOnly cookies** (`accessToken` and
/// `refreshToken`) and every protected route reads the cookie through
/// `getUserFromToken()`. A mobile client therefore has to behave like a browser
/// and replay those cookies on each request, which is what this store does.
///
/// The last known user is persisted too, so a cold start (or a sleeping
/// backend) still opens on the app instead of bouncing to the login screen.
class SessionStore {
  SessionStore._();

  static const _kCookies = 'session.cookies';
  static const _kBaseUrl = 'config.base_url';
  static const _kUserId = 'session.user_id';
  static const _kUser = 'session.user';

  static final Map<String, String> _cookies = <String, String>{};
  static SharedPreferences? _prefs;
  static int? _userId;
  static SessionUser? _user;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;

    final raw = prefs.getString(_kCookies);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _cookies
          ..clear()
          ..addAll(decoded.map((key, value) => MapEntry(key, '$value')));
      } catch (_) {
        _cookies.clear();
      }
    }

    _userId = prefs.getInt(_kUserId);

    final rawUser = prefs.getString(_kUser);
    if (rawUser != null && rawUser.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawUser);
        if (decoded is Map) {
          _user = SessionUser.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {
        _user = null;
      }
    }

    final savedBaseUrl = prefs.getString(_kBaseUrl);
    if (savedBaseUrl != null && savedBaseUrl.trim().isNotEmpty) {
      AppConfig.baseUrl = savedBaseUrl.trim();
    }
  }

  static Future<void> setBaseUrl(String value) async {
    final cleaned = value.trim().replaceAll(RegExp(r'/+$'), '');
    AppConfig.baseUrl = cleaned;
    await _prefs?.setString(_kBaseUrl, cleaned);
  }

  static String get cookieHeader =>
      _cookies.entries.map((entry) => '${entry.key}=${entry.value}').join('; ');

  /// The session survives as long as either token is stored: an expired access
  /// token is renewed from the refresh token, so it must not count as "signed
  /// out".
  static bool get hasSession =>
      _cookies.containsKey('accessToken') ||
      _cookies.containsKey('refreshToken');

  static bool get hasRefreshToken => _cookies.containsKey('refreshToken');

  static int? get userId => _userId;

  /// The last user the backend confirmed, reused while offline.
  static SessionUser? get cachedUser => _user;

  static Future<void> saveUser(SessionUser? user) async {
    _user = user;
    if (user == null) {
      await _prefs?.remove(_kUser);
      return;
    }
    await _prefs?.setString(_kUser, jsonEncode(user.toJson()));
  }

  /// Expiry of the stored access token, or null when it cannot be read.
  static DateTime? get accessTokenExpiry {
    final token = _cookies['accessToken'];
    if (token == null || token.isEmpty) return null;

    final parts = token.split('.');
    if (parts.length != 3) return null;

    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map) return null;
      final exp = payload['exp'];
      if (exp is! num) return null;
      return DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
    } catch (_) {
      return null;
    }
  }

  /// True when the access token is missing/expired (or about to expire), so the
  /// caller can rotate the session before sending the request instead of
  /// waiting for a 401.
  static bool get needsRefresh {
    if (!hasRefreshToken) return false;

    final token = _cookies['accessToken'];
    if (token == null || token.isEmpty) return true;

    final expiry = accessTokenExpiry;
    if (expiry == null) return false;

    return DateTime.now().isAfter(expiry.subtract(const Duration(minutes: 2)));
  }

  /// Reads `set-cookie` headers from a response and keeps the auth cookies.
  static Future<void> captureCookies(List<String>? setCookieHeaders) async {
    if (setCookieHeaders == null || setCookieHeaders.isEmpty) return;

    var changed = false;
    // Some servers (and proxies) collapse multiple Set-Cookie headers into a
    // single comma-joined string. Split those back apart so neither cookie is
    // dropped (dropping refreshToken is what caused the silent logouts).
    final expanded = <String>[];
    for (final header in setCookieHeaders) {
      expanded.addAll(header.split(RegExp(r',\s*(?=[A-Za-z0-9_]+=)')));
    }
    for (final header in expanded) {
      final firstPart = header.split(';').first.trim();
      final separator = firstPart.indexOf('=');
      if (separator <= 0) continue;

      final name = firstPart.substring(0, separator).trim();
      final value = firstPart.substring(separator + 1).trim();

      if (value.isEmpty || value == 'deleted') {
        changed = _cookies.remove(name) != null || changed;
        continue;
      }

      if (_cookies[name] != value) {
        _cookies[name] = value;
        changed = true;
      }
    }

    if (changed) await _persistCookies();
  }

  static Future<void> setUserId(int? id) async {
    _userId = id;
    await _prefs?.setInt(_kUserId, id ?? 0);
  }

  static Future<void> clear() async {
    _cookies.clear();
    _userId = null;
    _user = null;
    await _persistCookies();
    await _prefs?.remove(_kUserId);
    await _prefs?.remove(_kUser);
  }

  static Future<void> _persistCookies() async {
    if (_cookies.isEmpty) {
      await _prefs?.remove(_kCookies);
      return;
    }
    await _prefs?.setString(_kCookies, jsonEncode(_cookies));
  }
}
