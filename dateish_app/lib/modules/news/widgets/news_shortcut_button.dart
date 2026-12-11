import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/widgets/app_buttons.dart';
import '../news_badge_controller.dart';

/// The one place that renders a news shortcut, so every entry point shows the
/// same unseen-news badge.
///
/// Leave [onTap] null for a non-navigating indicator (used on the News screen
/// itself).
class NewsShortcutButton extends StatelessWidget {
  const NewsShortcutButton({
    super.key,
    this.onTap,
    this.size = 40,
    this.iconSize = 16,
    this.background,
    this.color = Colors.white,
    this.tooltip = 'News',
  });

  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color? background;
  final Color color;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    // Without the shared controller there is nothing observable to watch, so
    // keep the plain icon (used by widget tests and any early screen).
    if (!Get.isRegistered<NewsBadgeController>()) return _button(0);

    final controller = Get.find<NewsBadgeController>();
    return Obx(() => _button(controller.unseenCount.value));
  }

  Widget _button(int count) {
    if (onTap != null) {
      return CircleIconButton(
        icon: Icons.newspaper_rounded,
        iconSize: iconSize,
        size: size,
        color: color,
        background: background,
        tooltip: tooltip,
        badge: count,
        onTap: onTap,
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: background ?? Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(Icons.newspaper_rounded, size: iconSize, color: color),
          ),
        ),
        if (count > 0)
          Positioned(right: -2, top: -2, child: CountBadge(count: count)),
      ],
    );
  }
}
