import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../models/friend_models.dart';
import '../models/json_utils.dart';
import '../models/post_models.dart';
import '../models/user_models.dart';

class ProfilePayload {
  const ProfilePayload({
    required this.user,
    required this.posts,
    required this.count,
    required this.page,
    this.friendship = const FriendshipState(),
    this.postsHidden = false,
  });

  final ProfileUser user;
  final List<Post> posts;
  final int count;
  final int page;

  /// Relationship between the viewer and this profile (`/api/users/:username`).
  final FriendshipState friendship;

  /// Posts exist but are hidden because the account is private.
  final bool postsHidden;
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
      postsHidden: asBool(data['postsHidden']),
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
      friendship: FriendshipState.fromJson(asMap(data['friendship'])),
      postsHidden: asBool(data['postsHidden']),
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

  /// PATCH /api/profile — edits the logged-in user's details.
  ///
  /// The backend validates everything (letters-only name, username rules and
  /// the once-per-30-days username change), so its message is surfaced as is.
  Future<void> updateProfile({
    required String fullName,
    required String username,
    required String gender,
    String? imagePath,
    String? imageName,
    String? imageMimeType,
  }) async {
    final fields = <String, String>{
      'fullname': fullName.trim(),
      'username': username.trim(),
      'gender': gender,
    };

    final form = FormData();
    fields.forEach((key, value) {
      form.fields.add(MapEntry(key, value));
    });

    if (imagePath != null && imagePath.isNotEmpty) {
      form.files.add(
        MapEntry(
          'dp',
          await MultipartFile.fromFile(
            imagePath,
            filename: imageName ?? 'profile.jpg',
            contentType: imageMimeType == null
                ? null
                : DioMediaType.parse(imageMimeType),
          ),
        ),
      );
    }

    await _api.patchMultipart('/api/profile', form);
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
