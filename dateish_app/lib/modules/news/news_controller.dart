import 'dart:async';

import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/app_toast.dart';
import '../../data/models/news_models.dart';
import '../../data/repositories/news_repository.dart';
import 'news_badge_controller.dart';

/// Which feed the news page shows.
enum NewsMode { unseen, seen, today }

/// Drives the news slider: category filter (null = all categories), the
/// unseen/seen/today tabs, cursor pagination and per-user seen tracking.
class NewsController extends GetxController {
  NewsController(this._repo);

  final NewsRepository _repo;

  final RxList<NewsCategory> categories = <NewsCategory>[].obs;

  /// null means "All categories" — the app's default filter.
  final RxnInt selectedCategoryId = RxnInt();
  final Rx<NewsMode> mode = NewsMode.unseen.obs;

  final RxList<NewsItem> items = <NewsItem>[].obs;
  final RxInt index = 0.obs;
  final RxString nextCursor = ''.obs;
  final RxBool hasMore = true.obs;
  final RxBool loading = true.obs;
  final RxBool loadingMore = false.obs;
  final RxString error = ''.obs;

  /// Slides already reported as seen, so swiping back never re-posts.
  final Set<int> _seenSent = <int>{};

  /// Guards against a slow response overwriting a newer tab/category.
  int _requestToken = 0;

  NewsItem? get current =>
      items.isEmpty ? null : items[index.value.clamp(0, items.length - 1)];

  @override
  void onInit() {
    super.onInit();
    unawaited(loadCategories());
    load();
  }

  Future<void> loadCategories() async {
    try {
      categories.assignAll(await _repo.categories());
    } catch (_) {
      // The chip row simply stays empty; the feed still works.
    }
  }

  void setMode(NewsMode value) {
    if (mode.value == value) return;
    mode.value = value;
    load();
  }

  void selectCategory(int? categoryId) {
    if (selectedCategoryId.value == categoryId) return;
    selectedCategoryId.value = categoryId;
    load();
  }

  Future<void> load() async {
    final token = ++_requestToken;
    loading.value = true;
    error.value = '';
    // `_seenSent` is intentionally kept across reloads: the same story can be
    // returned again (Today tab, category switch) and must only clear the
    // badge once.

    try {
      final page = await _fetch(cursor: null);
      if (token != _requestToken) return;

      items.assignAll(page.news);
      index.value = 0;
      nextCursor.value = page.nextCursor ?? '';
      hasMore.value = page.hasMore;

      // The badge belongs to the "news to look at" idea: opening the page
      // clears it for every slide it shows. With no unseen news left (and no
      // category narrowing the feed) it drops to zero straight away.
      if (mode.value == NewsMode.unseen &&
          items.isEmpty &&
          selectedCategoryId.value == null &&
          Get.isRegistered<NewsBadgeController>()) {
        Get.find<NewsBadgeController>().reset();
      }

      _markCurrentSeen();
    } on ApiException catch (exception) {
      if (token == _requestToken) error.value = exception.message;
    } catch (_) {
      if (token == _requestToken) error.value = 'Failed to load news';
    } finally {
      if (token == _requestToken) loading.value = false;
    }
  }

  Future<void> loadMore() async {
    if (loading.value ||
        loadingMore.value ||
        !hasMore.value ||
        nextCursor.value.isEmpty) {
      return;
    }

    final token = _requestToken;
    loadingMore.value = true;
    try {
      final page = await _fetch(cursor: nextCursor.value);
      if (token != _requestToken) return;

      final known = items.map((item) => item.id).toSet();
      items.addAll(page.news.where((item) => !known.contains(item.id)));
      nextCursor.value = page.nextCursor ?? '';
      hasMore.value = page.hasMore;
    } catch (_) {
      // Keep the slides we have; the next swipe retries.
    } finally {
      loadingMore.value = false;
    }
  }

  /// Called when the slider lands on a new slide.
  void onIndexChanged(int value) {
    index.value = value;
    if (hasMore.value && items.length - value <= 3) {
      unawaited(loadMore());
    }
    _markCurrentSeen();
  }

  Future<NewsPageResult> _fetch({String? cursor}) {
    final categoryId = selectedCategoryId.value;

    switch (mode.value) {
      case NewsMode.unseen:
        return _repo.unseen(categoryId: categoryId, cursor: cursor);
      case NewsMode.seen:
        return _repo.seen(categoryId: categoryId, cursor: cursor);
      case NewsMode.today:
        return _repo.today(categoryId: categoryId, cursor: cursor);
    }
  }

  /// Marks the visible slide as seen (best effort). Slides stay in the list so
  /// the user can still swipe back, exactly like the web.
  void _markCurrentSeen() {
    if (mode.value == NewsMode.seen) return;

    final item = current;
    if (item == null) return;
    if (!_seenSent.add(item.id)) return;
    if (mode.value == NewsMode.today && item.seenByMe) return;

    unawaited(_sendSeen(item));
  }

  Future<void> _sendSeen(NewsItem item) async {
    try {
      await _repo.markSeen(item.id);
      // The shortcut badges track the same count, so keep them in sync without
      // an extra request.
      if (Get.isRegistered<NewsBadgeController>()) {
        Get.find<NewsBadgeController>().decrement();
      }
      if (mode.value != NewsMode.today) return;

      final position = items.indexWhere((news) => news.id == item.id);
      if (position != -1) {
        items[position] = items[position].copyWith(seenByMe: true);
      }
    } catch (exception) {
      // A network hiccup is retried the next time the slide is shown.
      _seenSent.remove(item.id);
      if (exception is ApiException && exception.statusCode == 404) {
        final position = items.indexWhere((news) => news.id == item.id);
        if (position != -1) {
          items.removeAt(position);
          if (index.value >= items.length && index.value > 0) {
            index.value = items.length - 1;
          }
        }
      }
    }
  }

  /// Pull-to-refresh / toolbar reload: categories plus the current feed.
  Future<void> reload() async {
    if (loading.value) return;
    await loadCategories();
    await load();
    AppToast.success('News refreshed');
  }
}
