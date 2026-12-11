import 'json_utils.dart';
import 'user_models.dart';

/// News category (GET /api/news/categories).
class NewsCategory {
  const NewsCategory({
    required this.id,
    required this.slug,
    required this.label,
  });

  final int id;
  final String slug;
  final String label;

  factory NewsCategory.fromJson(Map<String, dynamic> json) => NewsCategory(
    id: asInt(json['id']),
    slug: asString(json['slug']),
    label: asString(json['label']),
  );
}

/// One news slide — GET /api/news, /api/news/seen and /api/news/today all
/// return the same object, with a couple of extra view fields per endpoint.
class NewsItem {
  const NewsItem({
    required this.id,
    required this.heading,
    required this.para,
    required this.imageUrl,
    required this.createdAt,
    required this.categories,
    this.postedBy,
    this.seenByMe = false,
    this.seenAt,
    this.seenId,
  });

  final int id;
  final String heading;
  final String para;
  final String imageUrl;
  final String? createdAt;
  final List<NewsCategory> categories;
  final UserSummary? postedBy;

  /// Set by /api/news/today (and by the local mark-seen call).
  final bool seenByMe;
  final String? seenAt;

  /// Cursor of the seen list (news_views.id).
  final int? seenId;

  factory NewsItem.fromJson(Map<String, dynamic> json) {
    final poster = json['postedBy'];
    return NewsItem(
      id: asInt(json['id']),
      heading: asString(json['heading']),
      para: asString(json['para']),
      imageUrl: asString(json['imageUrl']),
      createdAt: asStringOrNull(json['createdAt']),
      categories: asMapList(json['categories'])
          .map(NewsCategory.fromJson)
          .toList(growable: false),
      postedBy: poster is Map ? UserSummary.fromJson(asMap(poster)) : null,
      seenByMe: asBool(json['seenByMe']),
      seenAt: asStringOrNull(json['seenAt']),
      seenId: asIntOrNull(json['seenId']),
    );
  }

  NewsItem copyWith({bool? seenByMe}) => NewsItem(
    id: id,
    heading: heading,
    para: para,
    imageUrl: imageUrl,
    createdAt: createdAt,
    categories: categories,
    postedBy: postedBy,
    seenByMe: seenByMe ?? this.seenByMe,
    seenAt: seenAt,
    seenId: seenId,
  );
}
