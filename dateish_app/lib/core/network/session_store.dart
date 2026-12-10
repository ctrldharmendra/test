import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';

/// Persists the backend session.
///
/// The Next.js backend keeps auth in **httpOnly cookies** (`accessToken` and
/// `refreshToken`) and every protected route reads the cookie through
/// `getUserFromToken()`. A mobile client therefore has to behave like a browser
/// and replay those cookies on each request, which is what this store does.
class SessionStore {
  SessionStore._();

  static const _kCookies = 'session.cookies';
  static const _kBaseUrl = 'config.base_url';
  static const _kUserId = 'session.user_id';

  static final Map<String, String> _cookies = <String, String>{};
  static SharedPreferences? _prefs;
  static int? _userId;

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

  static String get cookieHeader => _cookies.entries
      .map((entry) => '${entry.key}=${entry.value}')
      .join('; ');

  static bool get hasSession => _cookies.containsKey('accessToken');

  static int? get userId => _userId;

  /// Reads `set-cookie` headers from a response and keeps the auth cookies.
  static Future<void> captureCookies(List<String>? setCookieHeaders) async {
    if (setCookieHeaders == null || setCookieHeaders.isEmpty) return;

        var changed = false;
    // Some servers (and proxies) collapse multiple Set-Cookie headers into a
    // single comma-joined string. Split those back apart so neither cookie is
    // dropped (dropping refreshToken is what caused the silent logouts).
    final expanded = <String>[];
    for (final header in setCookieHeaders) {
      expanded.addAll(
        header.split(RegExp(r',\s*(?=[A-Za-z0-9_]+=)')),
      );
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
    await _persistCookies();
    await _prefs?.remove(_kUserId);
  }

  static Future<void> _persistCookies() async {
    if (_cookies.isEmpty) {
      await _prefs?.remove(_kCookies);
      return;
    }
    await _prefs?.setString(_kCookies, jsonEncode(_cookies));
  }
}
