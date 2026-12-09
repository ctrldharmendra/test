import '../../core/network/api_client.dart';
import '../models/json_utils.dart';
import '../models/post_models.dart';
import '../models/user_models.dart';

class ProfilePayload {
  const ProfilePayload({
    required this.user,
    required this.posts,
    required this.count,
    required this.page,
  });

  final ProfileUser user;
  final List<Post> posts;
  final int count;
  final int page;
}

class SearchUsersPayload {
  const SearchUsersPayload({
    required this.users,
    required this.totalCount,
    required this.hasMore,
    required this.page,
  });

  final List<SearchUser> users;
  final int totalCount;
  final bool hasMore;
  final int page;
}

/// Explore / profile / people-search endpoints.
class DiscoverRepository {
  DiscoverRepository(this._api);

  final ApiClient _api;

  /// GET /api/explore with optional age/distance/gender filters.
  Future<List<ExploreUser>> explore({
    String? age,
    String? distance,
    String? gender,
  }) async {
    final data = await _api.get(
      '/api/explore',
      query: {'age': age, 'distance': distance, 'gender': gender},
    );
    return asMapList(data['users']).map(ExploreUser.fromJson).toList();
  }

  /// GET /api/profile — the logged-in user's own profile.
  Future<ProfilePayload> myProfile({int page = 1, int limit = 10}) async {
    final data = await _api.get(
      '/api/profile',
      query: {'page': page, 'limit': limit},
    );
    return ProfilePayload(
      user: ProfileUser.fromJson(asMap(data['user'])),
      posts: asMapList(data['posts']).map(Post.fromJson).toList(),
      count: asInt(data['count']),
      page: asInt(data['page'], 1),
    );
  }

  /// GET /api/users/:username — another user's profile.
  ///
  /// `source` gates the profile-view notification (explore | feed | search),
  /// exactly like the web passes `?source=`.
  Future<ProfilePayload> userProfile(
    String username, {
    String? source,
    int page = 1,
    int limit = 10,
  }) async {
    final data = await _api.get(
      '/api/users/$username',
      query: {'source': source, 'page': page, 'limit': limit},
    );
    return ProfilePayload(
      user: ProfileUser.fromJson(asMap(data['user'])),
      posts: asMapList(data['posts']).map(Post.fromJson).toList(),
      count: asInt(data['count']),
      page: asInt(data['page'], 1),
    );
  }

  /// GET /api/users/search
  Future<SearchUsersPayload> searchUsers(
    String query, {
    int page = 1,
    int limit = 20,
  }) async {
    final data = await _api.get(
      '/api/users/search',
      query: {'q': query, 'page': page, 'limit': limit},
    );
    return SearchUsersPayload(
      users: asMapList(data['users']).map(SearchUser.fromJson).toList(),
      totalCount: asInt(data['totalCount']),
      hasMore: asBool(data['hasMore']),
      page: asInt(data['page'], page),
    );
  }

  /// POST /api/users/:username/dp-likes
  Future<({bool liked, int likeCount})> toggleDpLike(String username) async {
    final data = await _api.post('/api/users/$username/dp-likes');
    return (
      liked: asBool(data['liked']),
      likeCount: asInt(data['likeCount']),
    );
  }
}
