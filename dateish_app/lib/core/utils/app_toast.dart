import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../theme/app_colors.dart';

/// Lightweight replacement for react-hot-toast used across the web app.
///
/// Toasts are rendered at the top of the screen like the web's Toaster
/// (`position="top-right"`), with the same dark visual language. Each kind has
/// its own accent so a success never looks like an error: green for success,
/// red for errors and a neutral pink for plain info.
class AppToast {
  AppToast._();

  static void success(String message, {String title = 'Success'}) => _show(
    title: title,
    message: message,
    icon: Icons.check_circle,
    accent: AppColors.online,
  );

  static void error(String message, {String title = 'Something went wrong'}) =>
      _show(
        title: title,
        message: message,
        icon: Icons.error_outline,
        accent: AppColors.accent,
      );

  static void info({required String title, required String message}) => _show(
    title: title,
    message: message,
    icon: Icons.notifications_none,
    accent: AppColors.pink,
  );

  static void _show({
    required String title,
    required String message,
    required IconData icon,
    required Color accent,
  }) {
    final context = Get.context;
    if (context == null) {
      // No UI attached (e.g. during tests) — still surface the message.
      debugPrint('[$title] $message');
      return;
    }

    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.TOP,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      borderRadius: 16,
      backgroundColor: Color.alphaBlend(
        accent.withValues(alpha: 0.16),
        AppColors.toastBackground,
      ),
      colorText: Colors.white,
      icon: Icon(icon, color: accent, size: 20),
      borderColor: accent.withValues(alpha: 0.5),
      borderWidth: 1,
      shouldIconPulse: false,
      duration: const Duration(seconds: 3),
      isDismissible: true,
      forwardAnimationCurve: Curves.easeOutCubic,
      titleText: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      messageText: Text(
        message,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Color(0xB3FFFFFF),
          fontSize: 12,
          height: 1.35,
        ),
      ),
      snackStyle: SnackStyle.FLOATING,
      overlayBlur: 0,
    );
  }
}
