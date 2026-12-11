import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small typed wrapper around SharedPreferences for app-level preferences.
///
/// These live outside the session store on purpose: logging out must not reset
/// the user's chosen start screen.
class AppPreferences extends GetxService {
  static const String _kNewsDefaultHome = 'preferences.news_default_home';

  static SharedPreferences? _prefs;

  /// When true the app opens on the News page instead of Explore.
  final RxBool newsAsDefaultHome = false.obs;

  Future<AppPreferences> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    newsAsDefaultHome.value = _prefs?.getBool(_kNewsDefaultHome) ?? false;
    return this;
  }

  Future<void> setNewsAsDefaultHome(bool value) async {
    newsAsDefaultHome.value = value;
    await _prefs?.setBool(_kNewsDefaultHome, value);
  }
}
