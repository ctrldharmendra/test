import 'json_utils.dart';
import 'user_models.dart';

class Post {
  const Post({
    required this.id,
    required this.caption,
    required this.imageUrl,
    required this.createdAt,
    required this.likeCount,
    required this.likedByMe,
    required this.user,
    this.isOnline = false,
  });

  final int id;
  final String? caption;
  final String? imageUrl;
  final String? createdAt;
  final int likeCount;
  final bool likedByMe;
  final bool isOnline;
  final UserSummary user;

  factory Post.fromJson(Map<String, dynamic> json) => Post(
    id: asInt(json['id']),
    caption: asStringOrNull(json['caption']),
    imageUrl: asStringOrNull(json['imageUrl']),
    createdAt: asStringOrNull(json['createdAt']),
    likeCount: asInt(json['likeCount']),
    likedByMe: asBool(json['likedByMe']),
    isOnline: asBool(json['isOnline']),
    // GET /api/post nests the author under `user`, while POST /api/post
    // returns the same fields flat (userId + username).
    user: UserSummary.fromJson(
      json['user'] is Map ? asMap(json['user']) : json,
    ),
  );

  Post copyWith({
    int? likeCount,
    bool? likedByMe,
    bool? isOnline,
    String? caption,
  }) {
    return Post(
      id: id,
      caption: caption ?? this.caption,
      imageUrl: imageUrl,
      createdAt: createdAt,
      likeCount: likeCount ?? this.likeCount,
      likedByMe: likedByMe ?? this.likedByMe,
      isOnline: isOnline ?? this.isOnline,
      user: user,
    );
  }
}

/// Row of the "liked by" sheet on the post screen.
class PostLiker {
  const PostLiker({
    required this.id,
    required this.username,
    required this.image,
  });

  final int id;
  final String username;
  final String image;

  factory PostLiker.fromJson(Map<String, dynamic> json) => PostLiker(
    id: asInt(json['id']),
    username: asString(json['username']),
    image: asString(json['dp']),
  );
}
