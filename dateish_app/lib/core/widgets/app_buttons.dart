import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// White pill button (primary action across dark screens).
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.icon,
    this.height = 52,
    this.filled = true,
    this.gradient = false,
    this.loadingLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final double height;
  final bool filled;

  /// Pink→red gradient used on the login screen's main CTA.
  final bool gradient;
  final String? loadingLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;

    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (loading) ...[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation(
                filled && !gradient ? Colors.black : Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
        ] else if (icon != null) ...[
          Icon(
            icon,
            size: 15,
            color: filled && !gradient ? Colors.black : Colors.white,
          ),
          const SizedBox(width: 8),
        ],
        Text(
          loading ? (loadingLabel ?? label) : label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: filled && !gradient ? Colors.black : Colors.white,
          ),
        ),
      ],
    );

    return Opacity(
      opacity: enabled || loading ? 1 : 0.4,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            height: height,
            decoration: BoxDecoration(
              color: gradient
                  ? null
                  : filled
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.06),
              gradient: gradient ? AppColors.primaryButton : null,
              borderRadius: BorderRadius.circular(16),
              border: filled || gradient
                  ? null
                  : Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Center(child: content),
          ),
        ),
      ),
    );
  }
}

/// Small red count bubble used on icon buttons and nav items.
///
/// Renders nothing for counts <= 0 and caps the label at `99+`.
class CountBadge extends StatelessWidget {
  const CountBadge({
    super.key,
    required this.count,
    this.borderColor = AppColors.background,
  });

  final int count;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      constraints: const BoxConstraints(minWidth: 15),
      height: 15,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(
          fontSize: 8,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Compact circular icon button used in headers and feed action rows.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 40,
    this.iconSize = 15,
    this.background,
    this.color = Colors.white,
    this.tooltip,
    this.badge = 0,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color? background;
  final Color color;
  final String? tooltip;

  /// Optional count bubble in the top-right corner (0 hides it).
  final int badge;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: background ?? Colors.white.withValues(alpha: 0.06),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Center(
                child: Icon(icon, size: iconSize, color: color),
              ),
              if (badge > 0)
                Positioned(right: 0, top: 0, child: CountBadge(count: badge)),
            ],
          ),
        ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
