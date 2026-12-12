import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/preferences/app_preferences.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_date.dart';
import '../../core/utils/di.dart';
import '../../data/repositories/notification_repository.dart';
import '../../routes/app_routes.dart';
import '../auth/auth_controller.dart';
import 'settings_controller.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = ensurePut<SettingsController>(
      () => SettingsController(
        Get.find<SettingsRepository>(),
        Get.find<AuthController>(),
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: Get.back,
        ),
        title: const Text(
          'Settings',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      body: Obx(() {
        final session = controller.session;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            _Section(
              title: 'Account',
              icon: Icons.person_outline,
              description: 'Your personal information',
              initiallyOpen: true,
              children: [
                _InfoRow(label: 'Full name', value: session?.fullName ?? '-'),
                _InfoRow(
                  label: 'Username',
                  value: '@${session?.username ?? '-'}',
                ),
                _InfoRow(label: 'Email', value: session?.email ?? '-'),
                _InfoRow(
                  label: 'Gender',
                  value: () {
                    final gender = session?.gender ?? '';
                    if (gender.isEmpty) return '-';
                    return '${gender[0].toUpperCase()}${gender.substring(1)}';
                  }(),
                ),
                _InfoRow(
                  label: 'Date of birth',
                  value: AppDate.longDate(session?.dob),
                ),
                _ActionRow(
                  label: 'Edit profile',
                  icon: Icons.edit_outlined,
                  onTap: () => Get.toNamed(AppRoutes.editProfile),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Section(
              title: 'Privacy',
              icon: Icons.shield_outlined,
              description: 'Who can see and reach you',
              initiallyOpen: true,
              children: [
                Obx(
                  () => _ToggleRow(
                    label: 'Private profile',
                    description: 'Only friends can see your posts and details. Others must send a friend request.',
                    value: controller.flags.isPrivate,
                    onChanged: (value) => controller.updatePrivacy(
                      controller.flags.copyWith(isPrivate: value),
                    ),
                  ),
                ),
                Obx(
                  () => _ToggleRow(
                    label: 'Profile view notifications',
                    description: 'Notify me when someone views my profile',
                    value: controller.profileViewNotify.value,
                    onChanged: (_) => controller.toggleProfileViewNotify(),
                  ),
                ),
                Obx(
                  () => _ToggleRow(
                    label: 'Last seen',
                    description:
                        "When turned off, you won't see others' last seen and nobody will see yours",
                    value: controller.lastSeenVisible.value,
                    onChanged: (_) => controller.toggleLastSeen(),
                  ),
                ),
                Obx(
                  () => _ToggleRow(
                    label: 'Show email on profile',
                    value: !controller.flags.hideEmail,
                    onChanged: (value) => controller.updatePrivacy(
                      controller.flags.copyWith(hideEmail: !value),
                    ),
                  ),
                ),
                Obx(
                  () => _ToggleRow(
                    label: 'Show profile photo',
                    value: !controller.flags.hideDp,
                    onChanged: (value) => controller.updatePrivacy(
                      controller.flags.copyWith(hideDp: !value),
                    ),
                  ),
                ),
                Obx(
                  () => _ToggleRow(
                    label: 'Show my posts on my profile',
                    value: !controller.flags.hidePosts,
                    onChanged: (value) => controller.updatePrivacy(
                      controller.flags.copyWith(hidePosts: !value),
                    ),
                  ),
                ),
                Obx(
                  () => _ToggleRow(
                    label: 'Show my posts in the feed',
                    value: !controller.flags.hidePostsFromFeed,
                    onChanged: (value) => controller.updatePrivacy(
                      controller.flags.copyWith(hidePostsFromFeed: !value),
                    ),
                  ),
                ),
                Obx(
                  () => _ToggleRow(
                    label: 'Show me in explore',
                    value: !controller.flags.hideFromExplore,
                    onChanged: (value) => controller.updatePrivacy(
                      controller.flags.copyWith(hideFromExplore: !value),
                    ),
                  ),
                ),
                Obx(
                  () => _ToggleRow(
                    label: 'Show distance',
                    value: !controller.flags.hideDistance,
                    onChanged: (value) => controller.updatePrivacy(
                      controller.flags.copyWith(hideDistance: !value),
                    ),
                  ),
                ),
                Obx(
                  () => _ToggleRow(
                    label: 'Show age',
                    value: !controller.flags.hideAge,
                    onChanged: (value) => controller.updatePrivacy(
                      controller.flags.copyWith(hideAge: !value),
                    ),
                  ),
                ),
                Obx(
                  () => _ToggleRow(
                    label: 'Show gender',
                    value: !controller.flags.hideGender,
                    onChanged: (value) => controller.updatePrivacy(
                      controller.flags.copyWith(hideGender: !value),
                    ),
                  ),
                ),
                Obx(
                  () => _ToggleRow(
                    label: 'Show address',
                    value: !controller.flags.hideAddress,
                    onChanged: (value) => controller.updatePrivacy(
                      controller.flags.copyWith(hideAddress: !value),
                    ),
                  ),
                ),
                Obx(
                  () => _ToggleRow(
                    label: 'Show who liked my profile photo',
                    value: !controller.flags.hideDpLikes,
                    onChanged: (value) => controller.updatePrivacy(
                      controller.flags.copyWith(hideDpLikes: !value),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Section(
              title: 'App',
              icon: Icons.auto_awesome_outlined,
              description: 'Choose what opens first',
              initiallyOpen: true,
              children: [
                Obx(() {
                  final prefs = Get.find<AppPreferences>();
                  return _ToggleRow(
                    label: 'Set news page as my home page',
                    description: 'Open the app on News instead of Explore. Saved on this device and kept after restarting.',
                    value: prefs.newsAsDefaultHome.value,
                    onChanged: prefs.setNewsAsDefaultHome,
                  );
                }),
              ],
            ),
            const SizedBox(height: 12),
            _Section(
              title: 'About',
              icon: Icons.info_outline,
              description: 'App information',
              children: const [
                _InfoRow(label: 'App', value: 'Dateish'),
                _InfoRow(label: 'Version', value: '1.0.0'),
              ],
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: () => _confirm(
                context,
                title: 'Logout',
                description: 'Are you sure you want to logout?',
                confirmLabel: 'Logout',
                onConfirm: controller.logout,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.25),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.logout, size: 16, color: AppColors.accent),
                    SizedBox(width: 8),
                    Text(
                      'Logout',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _confirm(
    BuildContext context, {
    required String title,
    required String description,
    required VoidCallback onConfirm,
    String confirmLabel = 'Confirm',
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 15)),
        content: Text(description, style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );

    if (result == true) onConfirm();
  }
}

class _Section extends StatefulWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.children,
    this.description,
    this.initiallyOpen = false,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final String? description;
  final bool initiallyOpen;

  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.border(0.025),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(0.07)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(widget.icon, size: 18, color: AppColors.accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (widget.description != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            widget.description!,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Colors.white.withValues(alpha: 0.3),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: Colors.white.withValues(alpha: 0.35),
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.border(0.06))),
              ),
              child: Column(children: widget.children),
            ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.55),
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right,
              size: 18,
              color: Colors.white.withValues(alpha: 0.35),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.description,
  });

  final String label;
  final String? description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 12.5)),
                if (description != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    description!,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.white.withValues(alpha: 0.3),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.accent,
          ),
        ],
      ),
    );
  }
}
