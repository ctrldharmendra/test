import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/models/user_models.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.user,
    required this.onTapAvatar,
    required this.postCount,
    required this.onToggleLike,
    this.actions = const [],
    this.showEmail = false,
    this.distanceLabel,
    this.online,
    this.showLastSeen = true,
  });

  final ProfileUser user;
  final VoidCallback onTapAvatar;
  final int postCount;

  /// Live presence from the socket list; falls back to the server payload.
  final bool? online;

  /// Null on your own profile: the backend rejects liking your own DP, exactly
  /// like the web profile which only shows the count.
  final VoidCallback? onToggleLike;
  final List<Widget> actions;
  final bool showEmail;
  final String? distanceLabel;

  /// False on your own profile: you do not need your last seen there.
  final bool showLastSeen;

  @override
  Widget build(BuildContext context) {
    final location = user.location ?? '';
    final distance =
        distanceLabel ??
        (user.distance == null
            ? ''
            : '${user.distance!.toStringAsFixed(1)} km');

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
      child: Column(
        children: [
          GestureDetector(
            onTap: onTapAvatar,
            child: Avatar(
              imageUrl: user.image,
              size: 104,
              name: user.fullName.isEmpty ? user.username : user.fullName,
              ring: true,
              online: online ?? user.isOnline,
              showOnlineDot: true,
              borderWidth: 3,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            user.fullName.isEmpty ? user.username : user.fullName,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '@${user.username}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.5),
            ),
          ),
          if (showEmail && user.email.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              user.email,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: Colors.white.withValues(alpha: 0.35),
              ),
            ),
          ],
          // Presence line. Empty when the backend withheld the timestamp, which
          // is exactly what happens when either side turned last seen off.
          if (showLastSeen &&
              !(online ?? user.isOnline) &&
              AppDate.lastSeenLabel(user.lastSeenAt).isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              AppDate.lastSeenLabel(user.lastSeenAt),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: Colors.white.withValues(alpha: 0.4),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            alignment: WrapAlignment.center,
            children: [
              if (user.age != null) _Chip(label: '${user.age} yrs'),
              if (user.gender.isNotEmpty)
                _Chip(label: _titleCase(user.gender)),
              if (distance.isNotEmpty)
                _Chip(label: distance, icon: Icons.near_me_outlined),
            ],
          ),
          if (location.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 12,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    location,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border(0.06)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _Stat(value: '$postCount', label: 'Posts'),
                ),
                Container(width: 1, height: 30, color: AppColors.border(0.08)),
                Expanded(
                  child: GestureDetector(
                    onTap: onToggleLike,
                    behavior: HitTestBehavior.opaque,
                    child: _Stat(
                      value: '${user.dpLikeCount}',
                      label: 'DP likes',
                      icon: user.dpLikedByMe
                          ? Icons.favorite
                          : Icons.favorite_border,
                      iconColor: user.dpLikedByMe
                          ? AppColors.accent
                          : Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(children: actions),
          ],
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  static String _titleCase(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1).toLowerCase();
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 260),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.border(0.06),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border(0.08)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 11, color: Colors.white.withValues(alpha: 0.5)),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                softWrap: true,
                style: TextStyle(
                  fontSize: 10.5,
                  color: Colors.white.withValues(alpha: 0.7),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    this.icon,
    this.iconColor,
  });

  final String value;
  final String label;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            if (icon != null) ...[
              const SizedBox(width: 5),
              Icon(icon, size: 14, color: iconColor),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            letterSpacing: 0.4,
            color: Colors.white.withValues(alpha: 0.4),
          ),
        ),
      ],
    );
  }
}
