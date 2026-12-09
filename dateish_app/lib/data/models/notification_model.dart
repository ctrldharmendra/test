import 'json_utils.dart';

/// Row of GET /api/notifications.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.actorId,
    required this.type,
    required this.postId,
    required this.isSeen,
    required this.isRead,
    required this.createdAt,
    required this.userId,
    required this.username,
    required this.fullName,
    required this.image,
  });

  final int id;
  final int actorId;
  final String type;
  final int? postId;
  final bool isSeen;
  final bool isRead;
  final String? createdAt;

  /// Actor user fields (joined by the backend).
  final int userId;
  final String username;
  final String fullName;
  final String image;

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: asInt(json['not_id']),
        actorId: asInt(json['actor_id']),
        type: asString(json['type']),
        postId: asIntOrNull(json['post_id']),
        isSeen: asBool(json['is_seen']),
        isRead: asBool(json['is_read']),
        createdAt: asStringOrNull(json['created_at']),
        userId: asInt(json['user_id']),
        username: asString(json['username']),
        fullName: asString(json['fullname']),
        image: asString(json['dp']),
      );

  AppNotification copyWith({bool? isRead, bool? isSeen}) => AppNotification(
        id: id,
        actorId: actorId,
        type: type,
        postId: postId,
        isSeen: isSeen ?? this.isSeen,
        isRead: isRead ?? this.isRead,
        createdAt: createdAt,
        userId: userId,
        username: username,
        fullName: fullName,
        image: image,
      );

  /// Notification copy shown in the list and in pushed alerts.
  String get actionText {
    switch (type) {
      case 'like':
        return 'liked your post';
      case 'comment':
        return 'commented on your post';
      case 'follow':
        return 'started following you';
      case 'share':
        return 'shared your post';
      case 'dp_like':
        return 'liked your profile picture';
      case 'profile_view':
        return 'Viewed your profile';
      default:
        return 'interacted with your post';
    }
  }
}

/// Result of GET /api/location/search.
class LocationResult {
  const LocationResult({
    required this.displayName,
    required this.latitude,
    required this.longitude,
  });

  final String displayName;
  final double latitude;
  final double longitude;

  factory LocationResult.fromJson(Map<String, dynamic> json) => LocationResult(
        displayName: asString(json['displayName']),
        latitude: asDoubleOrNull(json['latitude']) ?? 0,
        longitude: asDoubleOrNull(json['longitude']) ?? 0,
      );
}

/// Location chosen on the signup screens (GPS or manual search).
class PickedLocation {
  const PickedLocation({
    required this.latitude,
    required this.longitude,
    required this.displayName,
    required this.source,
  });

  final double latitude;
  final double longitude;
  final String displayName;

  /// `gps` or `manual` — maps to the `location_source` enum column.
  final String source;

  bool get isGps => source == 'gps';
}
