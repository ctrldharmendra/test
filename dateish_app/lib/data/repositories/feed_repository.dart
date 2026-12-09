import '../../core/network/api_client.dart';
import '../models/json_utils.dart';
import '../models/post_models.dart';

class PostsPage {
  const PostsPage({
    required this.posts,
    required this.nextCursor,
    required this.hasMore,
  });

  final List<Post> posts;
  final String? nextCursor;
  final bool hasMore;
}

class PostDetail {
  const PostDetail({required this.post, required this.likers});

  final Post post;
  final List<PostLiker> likers;
}

/// Feed and post endpoints.
class FeedRepository {
  FeedRepository(this._api);

  final ApiClient _api;

  /// GET /api/post (cursor paginated).
  Future<PostsPage> posts({String? cursor, int limit = 10}) async {
    final data = await _api.get(
      '/api/post',
      query: {'cursor': cursor, 'limit': limit},
    );
    return PostsPage(
      posts: asMapList(data['posts']).map(Post.fromJson).toList(),
      nextCursor: asStringOrNull(data['nextCursor']),
      hasMore: asBool(data['hasMore']),
    );
  }

  /// GET /api/post/:id
  Future<PostDetail> postById(int id) async {
    final data = await _api.get('/api/post/$id');
    return PostDetail(
      post: Post.fromJson(asMap(data['post'])),
      likers: asMapList(data['totalLikedUsers']).map(PostLiker.fromJson).toList(),
    );
  }

  /// POST /api/post/:id/like
  Future<({bool liked, int likeCount})> toggleLike(int postId) async {
    final data = await _api.post('/api/post/$postId/like');
    return (
      liked: asBool(data['liked']),
      likeCount: asInt(data['likeCount']),
    );
  }

  /// POST /api/post — multipart image + caption.
  Future<Post> createPost({
    required String imagePath,
    required String imageName,
    required String caption,
    String? mimeType,
  }) async {
    final data = await _api.uploadFile(
      path: '/api/post',
      field: 'image',
      filePath: imagePath,
      fileName: imageName,
      mimeType: mimeType,
      extra: {'caption': caption},
    );
    return Post.fromJson(asMap(data['post']));
  }
}
