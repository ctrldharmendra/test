import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/realtime/socket_service.dart';
import '../../core/utils/di.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/wheel_picker.dart';
import '../news/widgets/news_shortcut_button.dart';
import '../../data/models/user_models.dart';
import '../../data/repositories/discover_repository.dart';
import '../../routes/app_routes.dart';
import '../explore/explore_controller.dart';

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  late final FiltersController _filters;
  late final ExploreController _explore;

  /// Horizontal drag of the current card, kept so the card follows the finger.
  double _dragDx = 0;

  /// +1 when the next profile comes in from the right, -1 for the previous one.
  int _slideDirection = 1;

  @override
  void initState() {
    super.initState();
    _filters = ensurePut<FiltersController>(() => FiltersController());
    _explore = ensurePut<ExploreController>(
      () => ExploreController(
        Get.find<DiscoverRepository>(),
        _filters,
        Get.find<SocketService>(),
      ),
    );
  }

  void _openGenderSheet() {
    final options = const [
      ('', 'Any', '⚥', 'Show all genders'),
      ('male', 'Male', '♂', 'Show male profiles'),
      ('female', 'Female', '♀', 'Show female profiles'),
      ('other', 'Other', '⚧', 'Show other profiles'),
    ];
    String temp = _filters.gender.value;

    showAppSheet(
      context: context,
      title: "I'm interested in",
      child: StatefulBuilder(
        builder: (context, setSheetState) => Column(
          children: [
            for (final option in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  onTap: () => setSheetState(() => temp = option.$1),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: temp == option.$1
                          ? Colors.white.withValues(alpha: 0.1)
                          : Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(
                          alpha: temp == option.$1 ? 0.3 : 0.05,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            option.$3,
                            style: const TextStyle(fontSize: 18),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                option.$2,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                option.$4,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white.withValues(alpha: 0.4),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (temp == option.$1)
                          Container(
                            width: 26,
                            height: 26,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check,
                              size: 13,
                              color: Colors.black,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () {
                  _filters.gender.value = temp;
                  Navigator.of(context).pop();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openDistanceSheet() {
    String temp = _filters.distance.value;
    final values = List.generate(100, (index) => index + 1);

    showAppSheet(
      context: context,
      title: 'Maximum distance',
      child: StatefulBuilder(
        builder: (context, setSheetState) => Column(
          children: [
            GestureDetector(
              onTap: () => setSheetState(() => temp = ''),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: temp.isEmpty
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: Colors.white.withValues(
                      alpha: temp.isEmpty ? 0.3 : 0.1,
                    ),
                  ),
                ),
                child: Text(
                  'Default — 10 km',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: temp.isEmpty ? Colors.black : Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            WheelPicker<int>(
              values: values,
              value: int.tryParse(temp) ?? 10,
              suffix: 'km',
              onChanged: (value) => setSheetState(() => temp = '$value'),
            ),
            Text(
              temp.isEmpty
                  ? 'Default: show people within 10 km'
                  : 'Show people within $temp km',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: Colors.white.withValues(alpha: 0.4),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () {
                  _filters.distance.value = temp;
                  Navigator.of(context).pop();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAgeSheet() {
    String temp = _filters.age.value;
    final values = List.generate(83, (index) => index + 18);

    showAppSheet(
      context: context,
      title: 'Age',
      child: StatefulBuilder(
        builder: (context, setSheetState) => Column(
          children: [
            GestureDetector(
              onTap: () => setSheetState(() => temp = ''),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: temp.isEmpty
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: Colors.white.withValues(
                      alpha: temp.isEmpty ? 0.3 : 0.1,
                    ),
                  ),
                ),
                child: Text(
                  'All ages',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: temp.isEmpty ? Colors.black : Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            WheelPicker<int>(
              values: values,
              value: int.tryParse(temp) ?? 25,
              onChanged: (value) => setSheetState(() => temp = '$value'),
            ),
            Text(
              temp.isEmpty ? 'Show all ages' : 'Show people aged $temp+',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: Colors.white.withValues(alpha: 0.4),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () {
                  _filters.age.value = temp;
                  Navigator.of(context).pop();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDistanceHelp() {
    Get.dialog(
      AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'The distance may not be 100% accurate.',
          style: TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
        ),
        content: const Text(
          'The distance you see here is the distance between you and that '
          'particular user.\n\nThis distance may not be so accurate because it '
          'is mapped from point A to point B.',
          style: TextStyle(fontSize: 13, height: 1.5, color: Color(0xFF475569)),
        ),
        actions: [TextButton(onPressed: Get.back, child: const Text('Okay'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Dateish',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          'People near you',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  NewsShortcutButton(
                    background: Colors.white.withValues(alpha: 0.1),
                    onTap: () => Get.toNamed(AppRoutes.news),
                  ),
                  const SizedBox(width: 8),
                  CircleIconButton(
                    icon: Icons.refresh_rounded,
                    iconSize: 17,
                    background: Colors.white.withValues(alpha: 0.1),
                    onTap: _explore.fetch,
                  ),
                ],
              ),
            ),
            // Filters
            Obx(
              () => SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  children: [
                    _filterChip(
                      icon: Icons.transgender,
                      label: _filters.gender.value.isEmpty
                          ? 'Any'
                          : _filters.gender.value[0].toUpperCase() +
                                _filters.gender.value.substring(1),
                      onTap: _openGenderSheet,
                    ),
                    _filterChip(
                      icon: Icons.location_on,
                      label: _filters.distance.value.isEmpty
                          ? '10 km'
                          : '${_filters.distance.value} km',
                      onTap: _openDistanceSheet,
                    ),
                    _filterChip(
                      icon: Icons.cake_outlined,
                      label: _filters.age.value.isEmpty
                          ? 'All ages'
                          : _filters.age.value,
                      onTap: _openAgeSheet,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Obx(() {
                if (_explore.loading.value) {
                  return const ExploreSkeleton();
                }
                if (_explore.error.value.isNotEmpty) {
                  return ErrorState(
                    message: _explore.error.value,
                    onRetry: _explore.fetch,
                  );
                }
                if (_explore.users.isEmpty) {
                  return const EmptyState(
                    icon: Icons.person_search_outlined,
                    title: 'No profiles found',
                    description:
                        'Try widening the distance or removing the age filter.',
                  );
                }
                return _swipeArea(_explore.currentUser!);
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 12, color: Colors.white.withValues(alpha: 0.6)),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right,
                size: 8,
                color: Colors.white.withValues(alpha: 0.4),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The card plus its swipe interaction: while dragging it follows the finger
  /// (with a slight tilt) and on release the next/previous profile slides in
  /// with a fade + scale, so browsing never feels static.
  Widget _swipeArea(ExploreUser user) {
    return GestureDetector(
      onHorizontalDragUpdate: (details) {
        setState(() {
          _dragDx = (_dragDx + details.delta.dx).clamp(-110.0, 110.0);
        });
      },
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        final shouldSwitch = velocity.abs() > 180 || _dragDx.abs() > 60;
        if (shouldSwitch) {
          if (velocity < 0 || (velocity == 0 && _dragDx < 0)) {
            _goNext();
          } else {
            _goPrevious();
          }
        }
        setState(() => _dragDx = 0);
      },
      onHorizontalDragCancel: () => setState(() => _dragDx = 0),
      child: Transform.translate(
        offset: Offset(_dragDx, 0),
        child: Transform.rotate(
          angle: _dragDx / 2600,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 340),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              final incoming = child.key == ValueKey<int>(user.id);
              final from = Offset(
                (incoming ? 0.32 : -0.32) * _slideDirection,
                0.04,
              );
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: from,
                    end: Offset.zero,
                  ).animate(animation),
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.94,
                      end: 1,
                    ).animate(animation),
                    child: child,
                  ),
                ),
              );
            },
            child: KeyedSubtree(
              key: ValueKey<int>(user.id),
              child: _buildCard(user),
            ),
          ),
        ),
      ),
    );
  }

  void _goNext() {
    if (_explore.index.value >= _explore.users.length - 1) return;
    HapticFeedback.selectionClick();
    setState(() => _slideDirection = 1);
    _explore.next();
  }

  void _goPrevious() {
    if (_explore.index.value <= 0) return;
    HapticFeedback.selectionClick();
    setState(() => _slideDirection = -1);
    _explore.previous();
  }

  Widget _buildCard(ExploreUser user) {
    final image = ApiClient.resolveMediaUrl(user.image);
    final online = _explore.isOnline(user);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (image.isEmpty)
              const ColoredBox(color: AppColors.card)
            else
              CachedNetworkImage(
                imageUrl: image,
                fit: BoxFit.cover,
                placeholder: (_, _) => const ColoredBox(color: AppColors.card),
                errorWidget: (_, _, _) =>
                    const ColoredBox(color: AppColors.card),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x4D000000),
                    Colors.transparent,
                    Color(0xE6000000),
                  ],
                  stops: [0, 0.35, 1],
                ),
              ),
            ),
            // Top row
            Positioned(
              left: 16,
              right: 16,
              top: 16,
              child: Row(
                children: [
                  _pill(
                    '${_explore.index.value + 1} / ${_explore.users.length}',
                  ),
                  const Spacer(),
                  _pill(
                    '${user.distance ?? '–'} km',
                    icon: Icons.location_on,
                    trailing: GestureDetector(
                      onTap: _showDistanceHelp,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Icon(
                          Icons.help_outline,
                          size: 11,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Bottom content
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (online)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(
                              color: AppColors.online,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0xCC4ADE80),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${user.gender == 'Male' ? 'He' : 'She'} is Online',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Text(
                    user.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@${user.username}',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 11,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${user.distance ?? '–'} km away',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: _showDistanceHelp,
                        child: Icon(
                          Icons.help_outline,
                          size: 11,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Controls
                  Row(
                    children: [
                      _navButton(
                        icon: Icons.chevron_left,
                        enabled: _explore.index.value > 0,
                        onTap: _goPrevious,
                      ),
                      const Spacer(),
                      Obx(
                        () => GestureDetector(
                          onTap: _explore.toggleLike,
                          child: Container(
                            width: 52,
                            height: 52,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x59000000),
                                  blurRadius: 30,
                                  offset: Offset(0, 10),
                                ),
                              ],
                            ),
                            child: _explore.likeLoading.value
                                ? const Center(
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation(
                                          AppColors.accent,
                                        ),
                                      ),
                                    ),
                                  )
                                : Icon(
                                    user.dpLikedByMe
                                        ? Icons.favorite
                                        : Icons.favorite_border,
                                    color: AppColors.accent,
                                    size: 21,
                                  ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      _navButton(
                        icon: Icons.chevron_right,
                        enabled:
                            _explore.index.value < _explore.users.length - 1,
                        onTap: _goNext,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () => Get.toNamed(
                      AppRoutes.userProfile,
                      arguments: {
                        'username': user.username,
                        'source': 'explore',
                      },
                    ),
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Visit Profile',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(
                            Icons.open_in_new,
                            size: 11,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pill(String text, {IconData? icon, Widget? trailing}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: Colors.white),
            const SizedBox(width: 5),
          ],
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 11)),
          ?trailing,
        ],
      ),
    );
  }

  Widget _navButton({
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Opacity(
      opacity: enabled ? 1 : 0.3,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Icon(icon, size: 13, color: Colors.white),
        ),
      ),
    );
  }
}
