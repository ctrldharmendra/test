import 'package:dateish_app/core/network/api_client.dart';
import 'package:dateish_app/core/preferences/app_preferences.dart';
import 'package:dateish_app/core/theme/app_theme.dart';
import 'package:dateish_app/data/models/news_models.dart';
import 'package:dateish_app/data/repositories/news_repository.dart';
import 'package:dateish_app/modules/news/news_badge_controller.dart';
import 'package:dateish_app/modules/news/news_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _categories = [
  NewsCategory(id: 1, slug: 'developer_news', label: 'Developer News'),
  NewsCategory(id: 2, slug: 'tech_news', label: 'Tech News'),
];

final _news = [
  const NewsItem(
    id: 7,
    heading: 'First heading',
    para: 'A paragraph that is long enough to be shown under the heading.',
    imageUrl: '',
    createdAt: '2026-12-11 09:00:00',
    categories: _categories,
  ),
];

/// Serves the three feeds without touching the network.
class _FakeNewsRepository extends NewsRepository {
  _FakeNewsRepository() : super(ApiClient());

  final List<int> seenCalls = <int>[];
  String lastMode = 'unseen';
  int? lastCategoryId;

  NewsPageResult _page() =>
      NewsPageResult(news: _news, nextCursor: null, hasMore: false);

  @override
  Future<List<NewsCategory>> categories() async => _categories;

  @override
  Future<NewsPageResult> unseen({int? categoryId, String? cursor}) async {
    lastMode = 'unseen';
    lastCategoryId = categoryId;
    return _page();
  }

  @override
  Future<NewsPageResult> seen({int? categoryId, String? cursor}) async {
    lastMode = 'seen';
    lastCategoryId = categoryId;
    return _page();
  }

  @override
  Future<NewsPageResult> today({int? categoryId, String? cursor}) async {
    lastMode = 'today';
    lastCategoryId = categoryId;
    return _page();
  }

  @override
  Future<int> unseenCount() async => 5;

  @override
  Future<void> markSeen(int newsId) async => seenCalls.add(newsId);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('news page renders its tabs, categories and first slide', (
    tester,
  ) async {
    await Get.putAsync<AppPreferences>(() => AppPreferences().init());
    final repository = _FakeNewsRepository();
    Get.put<NewsRepository>(repository);
    // No stored session in a widget test, so seed the badge count directly.
    final badge = NewsBadgeController(repository);
    Get.put<NewsBadgeController>(badge);
    badge.unseenCount.value = 5;

    await tester.pumpWidget(
      GetMaterialApp(theme: AppTheme.dark, home: const NewsPage()),
    );
    await tester.pumpAndSettle();

    // The news shortcut shows the unseen count (5 loaded, 1 slide now seen).
    expect(find.text('4'), findsOneWidget);

    expect(find.text('Unseen'), findsOneWidget);
    expect(find.text('Seen'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);

    // All categories is selected by default, so no categoryId is sent.
    expect(find.text('All'), findsOneWidget);
    expect(repository.lastCategoryId, isNull);
    expect(find.text('First heading'), findsOneWidget);
    expect(
      find.textContaining('paragraph that is long enough'),
      findsOneWidget,
    );

    // The visible slide is reported as seen.
    expect(repository.seenCalls, contains(7));
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching tabs and categories refetches the right feed', (
    tester,
  ) async {
    await Get.putAsync<AppPreferences>(() => AppPreferences().init());
    final repository = _FakeNewsRepository();
    Get.put<NewsRepository>(repository);

    await tester.pumpWidget(
      GetMaterialApp(theme: AppTheme.dark, home: const NewsPage()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(repository.lastMode, 'today');

    // The label also appears on the slide, so target the filter chip first.
    await tester.tap(find.text('Tech News').first);
    await tester.pumpAndSettle();
    expect(repository.lastCategoryId, 2);

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(repository.lastCategoryId, isNull);
    expect(tester.takeException(), isNull);
  });
}
