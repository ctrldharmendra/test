import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/config/app_config.dart';
import '../../core/notifications/local_notifications.dart';
import '../../core/preferences/app_preferences.dart';
import '../../core/theme/app_colors.dart';
import '../../routes/app_routes.dart';
import '../auth/auth_controller.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final auth = Get.find<AuthController>();
    final prefs = Get.find<AppPreferences>();
    await auth.bootstrap();
    if (!mounted) return;

    // Ask once the activity is on screen, so Android can show the dialog.
    LocalNotifications.requestPermission();

    // The two intro screens are a first-launch-only thing; after that they are
    // never shown again, even across logouts.
    if (!prefs.onboardingSeen.value) {
      Get.offAllNamed(AppRoutes.onboarding);
      return;
    }

    if (auth.isLoggedIn) {
      // The user may have chosen News as the start screen; that choice is kept
      // in SharedPreferences so it survives restarts and recents cleanup.
      Get.offAllNamed(
        prefs.newsAsDefaultHome.value ? AppRoutes.news : AppRoutes.explore,
      );
      // A cold start from a tapped notification opens its target screen now
      // that the session and the route stack exist.
      LocalNotifications.flushPending();
    } else {
      Get.offAllNamed(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/dateishLogo.png',
              width: 84,
              height: 84,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 18),
            const Text(
              AppConfig.appName,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Meet people around you',
              style: TextStyle(
                fontSize: 11.5,
                color: Colors.white.withValues(alpha: 0.4),
              ),
            ),
            const SizedBox(height: 28),
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      ),
    );
  }
}
