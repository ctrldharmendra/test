/// Global runtime configuration for the Dateish mobile client.
///
/// [baseUrl] points at the existing Next.js backend (unchanged). The default is
/// the Android emulator loopback for the dev machine; it can be overridden at
/// runtime from the login screen (saved with SharedPreferences) or at build
/// time with `--dart-define=API_BASE_URL=http://192.168.1.5:3000`.
class AppConfig {
  AppConfig._();

  static const String _envBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  /// Android emulator: 10.0.2.2 is the host machine's localhost.
  static const String defaultBaseUrl = 'https://test-6dzs.onrender.com';

  static String baseUrl = _envBaseUrl.isNotEmpty
      ? _envBaseUrl
      : defaultBaseUrl;

  /// Web client id used by the backend to verify Google ID tokens. It is read
  /// from the backend (`GET /api/auth/google`) when not provided at build time
  /// so the repo's .env never has to be duplicated into the app.
  static const String _envGoogleClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '',
  );

  static String? googleServerClientId =
      _envGoogleClientId.isNotEmpty ? _envGoogleClientId : null;

  static const String appName = 'Dateish';

  /// Socket.io endpoint served by server.js.
  static const String socketPath = '/api/socket_io';
}
