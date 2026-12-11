import '../../core/network/api_client.dart';
import '../models/json_utils.dart';
import '../models/news_models.dart';

class NewsPageResult {
  const NewsPageResult({
    required this.news,
    required this.nextCursor,
    required this.hasMore,
  });

  final List<NewsItem> news;
  final String? nextCursor;
  final bool hasMore;
}

/// News endpoints (unseen slider, seen list, today's news, categories).
///
/// Every call is cookie-authenticated by [ApiClient], exactly like the web.
class NewsRepository {
  NewsRepository(this._api);

  final ApiClient _api;

  static const int pageSize = 10;

  /// GET /api/news/categories
  Future<List<NewsCategory>> categories() async {
    final data = await _api.get('/api/news/categories');
    return asMapList(data['categories'])
        .map(NewsCategory.fromJson)
        .toList(growable: false);
  }

  /// GET /api/news — unseen-only feed.
  Future<NewsPageResult> unseen({int? categoryId, String? cursor}) =>
      _page('/api/news', categoryId: categoryId, cursor: cursor);

  /// GET /api/news/seen — news already read, newest view first.
  Future<NewsPageResult> seen({int? categoryId, String? cursor}) =>
      _page('/api/news/seen', categoryId: categoryId, cursor: cursor);

  /// GET /api/news/today — every news posted today, seen or not.
  Future<NewsPageResult> today({int? categoryId, String? cursor}) =>
      _page('/api/news/today', categoryId: categoryId, cursor: cursor);

  /// GET /api/news/unseen-count — cheap count for the shortcut badges.
  Future<int> unseenCount() async {
    final data = await _api.get('/api/news/unseen-count');
    return asInt(data['unseenCount']);
  }

  /// POST /api/news/:id/seen — idempotent on the backend.
  Future<void> markSeen(int newsId) async {
    await _api.post('/api/news/$newsId/seen');
  }

  Future<NewsPageResult> _page(
    String path, {
    int? categoryId,
    String? cursor,
  }) async {
    final data = await _api.get(
      path,
      query: {'limit': pageSize, 'categoryId': categoryId, 'cursor': cursor},
    );
    return NewsPageResult(
      news: asMapList(data['news']).map(NewsItem.fromJson).toList(),
      nextCursor: asStringOrNull(data['nextCursor']),
      hasMore: asBool(data['hasMore']),
    );
  }
}
