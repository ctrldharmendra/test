import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/preferences/app_preferences.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_buttons.dart';
import '../../routes/app_routes.dart';
import '../auth/auth_controller.dart';

/// The two intro screens shown on the very first launch of the app.
///
/// Screen 1 explains what Dateish is about, screen 2 is honest about the app
/// still being under development. Once finished (or skipped) the choice is
/// saved so the intro never shows up again.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pager = PageController();
  int _page = 0;
  bool _finishing = false;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _next() {
    if (_page >= 1) {
      _finish();
      return;
    }
    _pager.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);

    final prefs = Get.find<AppPreferences>();
    await prefs.completeOnboarding();

    if (Get.isRegistered<AuthController>() &&
        Get.find<AuthController>().isLoggedIn) {
      Get.offAllNamed(
        prefs.newsAsDefaultHome.value ? AppRoutes.news : AppRoutes.explore,
      );
    } else {
      Get.offAllNamed(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // Same ambient rose/pink glow as the auth screens.
          const _AmbientGlow(),
          SafeArea(
            child: Column(
              children: [
                _header(),
                Expanded(
                  child: PageView(
                    controller: _pager,
                    onPageChanged: (index) => setState(() => _page = index),
                    children: const [
                      _FeatureSlide(),
                      _DevelopmentSlide(),
                    ],
                  ),
                ),
                _footer(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
      child: Row(
        children: [
          Image.asset(
            'assets/dateishLogo.png',
            width: 28,
            height: 28,
            fit: BoxFit.contain,
          ),
          const SizedBox(width: 8),
          const Text(
            'Dateish',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const Spacer(),
          // Skipping counts as having seen the intro.
          AnimatedOpacity(
            duration: const Duration(milliseconds: 180),
            opacity: _page == 0 ? 1 : 0,
            child: IgnorePointer(
              ignoring: _page != 0,
              child: TextButton(
                onPressed: _finish,
                child: Text(
                  'Skip',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer() {
    final last = _page == 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(2, (index) {
              final active = index == _page;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 20 : 7,
                height: 7,
                decoration: BoxDecoration(
                  gradient: active ? AppColors.primaryButton : null,
                  color: active ? null : Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(99),
                ),
              );
            }),
          ),
          const SizedBox(height: 14),
          AppButton(
            label: last ? 'Get started' : 'Next',
            icon: last ? Icons.check_rounded : Icons.arrow_forward_rounded,
            gradient: true,
            loading: _finishing,
            loadingLabel: 'Opening…',
            onPressed: _next,
          ),
        ],
      ),
    );
  }
}

class _FeatureSlide extends StatelessWidget {
  const _FeatureSlide();

  static const List<_Feature> _features = [
    _Feature(
      icon: Icons.near_me_rounded,
      title: 'Find people near you',
      description:
          'See the nearest people around you and start a chat right away.',
    ),
    _Feature(
      icon: Icons.auto_awesome_rounded,
      title: 'Share, explore, be friends',
      description:
          'Post your photos, browse your feed, explore people and become friends.',
    ),
    _Feature(
      icon: Icons.straighten_rounded,
      title: 'Distance in km & profile views',
      description:
          'See how far away someone is in km, and get notified who viewed your profile.',
    ),
    _Feature(
      icon: Icons.favorite_rounded,
      title: 'DP likes, post likes & tech news',
      description:
          'Collect likes on your DP and posts, and stay up to date with tech news.',
    ),
    _Feature(
      icon: Icons.shield_rounded,
      title: 'Everything under your control',
      description:
          'What you share and who can see it always stays in your hands.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _HeroImage('assets/onboarding/onboarding_1.jpg'),
          const SizedBox(height: 20),
          const Text(
            'What is Dateish about?',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'A simple app that brings the people around you closer.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 16),
          for (final feature in _features) ...[
            _FeatureTile(feature: feature),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _DevelopmentSlide extends StatelessWidget {
  const _DevelopmentSlide();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _HeroImage('assets/onboarding/onboarding_2.jpg'),
          const SizedBox(height: 20),
          Row(
            children: [
              _iconChip(Icons.construction_rounded),
              const SizedBox(width: 8),
              _iconChip(Icons.rocket_launch_rounded),
              const SizedBox(width: 8),
              _iconChip(Icons.bug_report_rounded),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'The app is still under development',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'You might feel inconveniences while using Dateish. We are working '
            'on it every day and new things keep landing — thank you for being '
            'patient with us.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.lightbulb_outline_rounded,
                  size: 18,
                  color: AppColors.orange,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'If something looks broken, pull down to refresh or reopen '
                    'the screen. Most rough edges are fixed by that.',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.45,
                      color: Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconChip(IconData icon) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: AppColors.pink.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.pink.withValues(alpha: 0.28)),
      ),
      child: Icon(icon, size: 17, color: AppColors.pink),
    );
  }
}

class _Feature {
  const _Feature({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({required this.feature});

  final _Feature feature;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.pink.withValues(alpha: 0.26),
                  AppColors.accent.withValues(alpha: 0.14),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: AppColors.pink.withValues(alpha: 0.3)),
            ),
            child: Icon(feature.icon, size: 17, color: AppColors.pink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  feature.title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  feature.description,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: Colors.white.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded illustration that fades into the screen background.
class _HeroImage extends StatelessWidget {
  const _HeroImage(this.asset);

  final String asset;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const ColoredBox(
                color: AppColors.card,
                child: Icon(Icons.image_outlined, color: Colors.white24),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x66000000)],
                  stops: [0.6, 1],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(1.1, -1),
            radius: 1.1,
            colors: [Color(0x33EC4899), Color(0x00080808)],
          ),
        ),
        child: SizedBox.expand(),
      ),
    );
  }
}
