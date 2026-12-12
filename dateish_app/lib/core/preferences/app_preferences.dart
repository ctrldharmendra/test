import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small typed wrapper around SharedPreferences for app-level preferences.
///
/// These live outside the session store on purpose: logging out must not reset
/// the user's chosen start screen.
class AppPreferences extends GetxService {
  static const String _kNewsDefaultHome = 'preferences.news_default_home';
  static const String _kOnboardingSeen = 'preferences.onboarding_seen';

  static SharedPreferences? _prefs;

  /// When true the app opens on the News page instead of Explore.
  final RxBool newsAsDefaultHome = false.obs;

  /// True once the two intro screens were shown, so they only ever appear on
  /// the very first launch of the app on this device.
  final RxBool onboardingSeen = false.obs;

  Future<AppPreferences> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    newsAsDefaultHome.value = _prefs?.getBool(_kNewsDefaultHome) ?? false;
    onboardingSeen.value = _prefs?.getBool(_kOnboardingSeen) ?? false;
    return this;
  }

  Future<void> setNewsAsDefaultHome(bool value) async {
    newsAsDefaultHome.value = value;
    await _prefs?.setBool(_kNewsDefaultHome, value);
  }

  Future<void> completeOnboarding() async {
    onboardingSeen.value = true;
    await _prefs?.setBool(_kOnboardingSeen, true);
  }
}
