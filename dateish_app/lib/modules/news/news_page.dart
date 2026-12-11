import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/network/api_client.dart';
import '../../core/preferences/app_preferences.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_date.dart';
import '../../core/utils/app_toast.dart';
import '../../core/utils/di.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/news_models.dart';
import '../../data/repositories/news_repository.dart';
import '../../routes/app_routes.dart';
import 'news_controller.dart';
import 'widgets/news_shortcut_button.dart';

/// Swipeable news page: the same unseen/seen/today tabs and category filter as
/// the web, with an extra "All categories" chip selected by default.
class NewsPage extends StatefulWidget {
  const NewsPage({super.key});

  @override
  State<NewsPage> createState() => _NewsPageState();
}

class _NewsPageState extends State<NewsPage> {
  late final NewsController _news;
  late final AppPreferences _prefs;
  late PageController _pager;
  late final List<Worker> _workers;

  @override
  void initState() {
    super.initState();
    _prefs = Get.find<AppPreferences>();
    _news = ensurePut<NewsController>(
      () => NewsController(Get.find<NewsRepository>()),
    );
    _pager = PageController(initialPage: _news.index.value);

    // A new tab or category starts a fresh list, so the slider must start over.
    _workers = [
      ever(_news.mode, (_) => _resetPager()),
      ever(_news.selectedCategoryId, (_) => _resetPager()),
    ];
  }

  @override
  void dispose() {
    for (final worker in _workers) {
      worker.dispose();
    }
    _pager.dispose();
    super.dispose();
  }

  void _resetPager() {
    if (!mounted) return;
    setState(() {
      final previous = _pager;
      _pager = PageController();
      // Disposing right away would break the outgoing frame; defer it.
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    });
  }

  void _goBack() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      Get.offAllNamed(AppRoutes.explore);
    }
  }

  Future<void> _toggleDefaultHome() async {
    final next = !_prefs.newsAsDefaultHome.value;
    await _prefs.setNewsAsDefaultHome(next);
    if (next) {
      AppToast.success('News is now your home page');
    } else {
      AppToast.success('Explore is your home page again');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(),
            _modeTabs(),
            _categoryChips(),
            Expanded(child: _slider()),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Row(
        children: [
          CircleIconButton(
            icon: Icons.arrow_back_ios_new,
            iconSize: 15,
            background: Colors.white.withValues(alpha: 0.06),
            onTap: _goBack,
          ),
          const SizedBox(width: 10),
          // Non-navigating news indicator: same badge, but we are already here.
          NewsShortcutButton(
            size: 36,
            iconSize: 17,
            color: AppColors.accent,
            background: AppColors.accent.withValues(alpha: 0.15),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'News',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
                Text(
                  'Swipe left or right to browse',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                ),
              ],
            ),
          ),
          // "Set news page as your default home page", saved on the device.
          Obx(() {
            final enabled = _prefs.newsAsDefaultHome.value;
            return Tooltip(
              message: enabled
                  ? 'News is your default home page (tap to undo)'
                  : 'Set news page as your default home page',
              child: GestureDetector(
                onTap: _toggleDefaultHome,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: enabled
                        ? AppColors.accent.withValues(alpha: 0.16)
                        : Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: enabled
                          ? AppColors.accent.withValues(alpha: 0.5)
                          : Colors.white.withValues(alpha: 0.07),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        enabled ? Icons.home_rounded : Icons.home_outlined,
                        size: 13,
                        color: enabled
                            ? AppColors.accent
                            : Colors.white.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        enabled ? 'Default' : 'Set home',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: enabled
                              ? AppColors.accent
                              : Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(width: 8),
          CircleIconButton(
            icon: Icons.refresh_rounded,
            iconSize: 17,
            background: Colors.white.withValues(alpha: 0.06),
            tooltip: 'Refresh news',
            onTap: _news.reload,
          ),
        ],
      ),
    );
  }

  Widget _modeTabs() {
    return Obx(
      () => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Row(
          children: [
            _tab('Unseen', NewsMode.unseen),
            _tab('Seen', NewsMode.seen),
            _tab('Today', NewsMode.today),
          ],
        ),
      ),
    );
  }

  Widget _tab(String label, NewsMode value) {
    final selected = _news.mode.value == value;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _news.setMode(value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: selected
                  ? Colors.black
                  : Colors.white.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoryChips() {
    return Obx(() {
      final categories = _news.categories;
      return SizedBox(
        height: 46,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          children: [
            _chip(
              label: 'All',
              selected: _news.selectedCategoryId.value == null,
              onTap: () => _news.selectCategory(null),
            ),
            for (final category in categories)
              _chip(
                label: category.label,
                selected: _news.selectedCategoryId.value == category.id,
                onTap: () => _news.selectCategory(category.id),
              ),
          ],
        ),
      );
    });
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent
                : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected
                  ? AppColors.accent
                  : Colors.white.withValues(alpha: 0.07),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: selected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.6),
            ),
          ),
        ),
      ),
    );
  }

  Widget _slider() {
    return Obx(() {
      if (_news.loading.value) {
        return const LoadingView(label: 'Loading news…');
      }

      if (_news.error.value.isNotEmpty) {
        return ErrorState(message: _news.error.value, onRetry: _news.load);
      }

      if (_news.items.isEmpty) {
        return EmptyState(
          icon: _news.mode.value == NewsMode.unseen
              ? Icons.check_circle_outline
              : Icons.newspaper_outlined,
          title: _emptyTitle,
          description: _emptyDescription,
          action: OutlinedButton(
            onPressed: _news.load,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Reload'),
          ),
        );
      }

      return Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pager,
              itemCount: _news.items.length,
              onPageChanged: _news.onIndexChanged,
              itemBuilder: (context, position) {
                final item = _news.items[position];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                  child: NewsSlide(key: ValueKey(item.id), news: item),
                );
              },
            ),
          ),
          _pagerFooter(),
        ],
      );
    });
  }

  String get _emptyTitle {
    switch (_news.mode.value) {
      case NewsMode.unseen:
        return 'All caught up';
      case NewsMode.seen:
        return 'Nothing seen yet';
      case NewsMode.today:
        return 'No news today';
    }
  }

  String get _emptyDescription {
    switch (_news.mode.value) {
      case NewsMode.unseen:
        return 'You have seen every news item in this filter. New stories will appear here as soon as they are posted.';
      case NewsMode.seen:
        return 'News you open will show up here, newest first.';
      case NewsMode.today:
        return 'News posted today will show up here — seen and unseen both.';
    }
  }

  Widget _pagerFooter() {
    return Obx(() {
      final total = _news.items.length;
      final index = _news.index.value.clamp(0, total - 1);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _arrow(
              icon: Icons.chevron_left,
              enabled: index > 0,
              onTap: () => _animateTo(index - 1),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 120,
              child: Text(
                _news.loadingMore.value
                    ? 'Loading…'
                    : '${index + 1} / $total${_news.hasMore.value ? '+' : ''}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.4),
                ),
              ),
            ),
            const SizedBox(width: 16),
            _arrow(
              icon: Icons.chevron_right,
              enabled: index < total - 1,
              onTap: () => _animateTo(index + 1),
            ),
          ],
        ),
      );
    });
  }

  void _animateTo(int position) {
    if (!_pager.hasClients) return;
    _pager.animateToPage(
      position,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _arrow({
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Opacity(
      opacity: enabled ? 1 : 0.3,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
          ),
          child: Icon(icon, size: 16, color: Colors.white),
        ),
      ),
    );
  }
}

/// One full-bleed news slide. The paragraph is plain text, never HTML.
class NewsSlide extends StatefulWidget {
  const NewsSlide({super.key, required this.news});

  final NewsItem news;

  @override
  State<NewsSlide> createState() => _NewsSlideState();
}

class _NewsSlideState extends State<NewsSlide> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final news = widget.news;
    final image = ApiClient.resolveMediaUrl(news.imageUrl);
    final para = news.para;
    final canExpand = para.length > 140;
    final isToday = news.seenByMe;

    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            fit: StackFit.expand,
            children: [
              if (image.isEmpty)
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF2A2A2A), Colors.black],
                    ),
                  ),
                )
              else
                CachedNetworkImage(
                  imageUrl: image,
                  fit: BoxFit.cover,
                  placeholder: (_, _) =>
                      const ColoredBox(color: AppColors.card),
                  errorWidget: (_, _, _) =>
                      const ColoredBox(color: AppColors.card),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x59000000),
                      Color(0x00000000),
                      Color(0xF2000000),
                    ],
                    stops: [0, 0.32, 1],
                  ),
                ),
              ),
              // Top pills
              Positioned(
                left: 16,
                right: 16,
                top: 16,
                child: Row(
                  children: [
                    _pill(
                      news.categories.isNotEmpty
                          ? news.categories.first.label
                          : 'News',
                    ),
                    const Spacer(),
                    _pill(AppDate.relativePostDate(news.createdAt)),
                  ],
                ),
              ),
              // Bottom content
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * 0.86,
                  ),
                  child: SingleChildScrollView(
                    physics: _expanded
                        ? const ClampingScrollPhysics()
                        : const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final category in news.categories)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.08),
                                  ),
                                ),
                                child: Text(
                                  category.label,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.85),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          news.heading,
                          maxLines: _expanded ? null : 4,
                          overflow: _expanded ? null : TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 22,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                        ),
                        if (para.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            para,
                            maxLines: _expanded ? null : 3,
                            overflow: _expanded ? null : TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.55,
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                        if (canExpand)
                          GestureDetector(
                            onTap: () => setState(() => _expanded = !_expanded),
                            child: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                _expanded ? 'Show less' : 'Read more',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.person,
                                size: 11,
                                color: Colors.white.withValues(alpha: 0.7),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                news.postedBy == null
                                    ? 'News team'
                                    : '${news.postedBy!.fullName.isNotEmpty ? news.postedBy!.fullName : news.postedBy!.username}'
                                          '${news.postedBy!.username.isNotEmpty ? ' @${news.postedBy!.username}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.white.withValues(alpha: 0.55),
                                ),
                              ),
                            ),
                            if (isToday)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  'Seen',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withValues(alpha: 0.7),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 10.5, color: Colors.white),
      ),
    );
  }
}
