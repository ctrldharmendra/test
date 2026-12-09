import 'package:flutter/material.dart';

/// Palette copied from the web app's Tailwind classes so the clone looks the
/// same on the phone.
class AppColors {
  AppColors._();

  static const Color background = Color(0xFF080808);
  static const Color card = Color(0xFF151515);
  static const Color menu = Color(0xFF171717);
  static const Color toastBackground = Color(0xFF1B1B1B);

  static const Color accent = Color(0xFFEF4444); // red-500
  static const Color rose = Color(0xFFF43F5E); // rose-500
  static const Color pink = Color(0xFFEC4899); // pink-500
  static const Color orange = Color(0xFFFB923C);

  static const Color online = Color(0xFF22C55E);
  static const Color onlineBright = Color(0xFF31FF00);
  static const Color readTick = Color(0xFF38BDF8);

  static const Color lightBackground = Color(0xFFCDCDCD);
  static const Color blue = Color(0xFF2563EB);

  static const Color textPrimary = Colors.white;
  static const Color textSecondary = Color(0x73FFFFFF); // white/45
  static const Color textTertiary = Color(0x59FFFFFF); // white/35

  static Color surface(double opacity) => Colors.white.withValues(alpha: opacity);
  static Color border(double opacity) => Colors.white.withValues(alpha: opacity);

  /// The fuchsia → pink → orange ring around profile pictures.
  static const LinearGradient avatarRing = LinearGradient(
    colors: [Color(0xFFD946EF), pink, orange],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient primaryButton = LinearGradient(
    colors: [pink, accent],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  /// Dark backdrop with the rose/pink ambient glows used on the auth screens.
  static const List<BoxShadow> softShadow = [
    BoxShadow(color: Color(0x33000000), blurRadius: 30, offset: Offset(0, 12)),
  ];
}
