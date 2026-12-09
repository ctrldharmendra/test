import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../network/api_client.dart';
import '../theme/app_colors.dart';

/// Circular avatar that tolerates missing/relative image paths and can render
/// the fuchsia→orange ring and the green online dot used all over the web app.
class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.imageUrl,
    this.size = 48,
    this.name = '',
    this.online = false,
    this.showOnlineDot = false,
    this.ring = false,
    this.borderWidth = 2,
    this.backgroundColor = AppColors.card,
    this.onTap,
  });

  final String? imageUrl;
  final double size;
  final String name;
  final bool online;
  final bool showOnlineDot;
  final bool ring;
  final double borderWidth;
  final Color backgroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final resolved = ApiClient.resolveMediaUrl(imageUrl);

    Widget avatar = ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: resolved.isEmpty
            ? _fallback()
            : CachedNetworkImage(
                imageUrl: resolved,
                fit: BoxFit.cover,
                placeholder: (_, _) => _fallback(),
                errorWidget: (_, _, _) => _fallback(),
              ),
      ),
    );

    if (ring) {
      avatar = Container(
        padding: const EdgeInsets.all(2),
        decoration: const BoxDecoration(
          gradient: AppColors.avatarRing,
          shape: BoxShape.circle,
        ),
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(
            color: AppColors.background,
            shape: BoxShape.circle,
          ),
          child: avatar,
        ),
      );
    }

    if (showOnlineDot) {
      final dotSize = size * (ring ? 0.28 : 0.26);
      avatar = Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          Positioned(
            right: ring ? 6 : 0,
            bottom: ring ? size * 0.18 : 0,
            child: Container(
              width: dotSize.clamp(10.0, 18.0),
              height: dotSize.clamp(10.0, 18.0),
              decoration: BoxDecoration(
                color: online ? AppColors.onlineBright : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.background,
                  width: borderWidth,
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (onTap == null) return avatar;
    return GestureDetector(onTap: onTap, child: avatar);
  }

  Widget _fallback() {
    final initial = name.trim().isEmpty
        ? '?'
        : name.trim().characters.first.toUpperCase();
    return Container(
      color: backgroundColor,
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.55),
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
