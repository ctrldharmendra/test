import '../../core/utils/app_date.dart';
import 'json_utils.dart';

/// "Dec 17, 2026" for the friend-request cooldown copy.
String? formatReRequestDate(String? value) {
  if (value == null || value.isEmpty) return null;
  final formatted = AppDate.longDate(value);
  return formatted.isEmpty ? null : formatted;
}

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
    this.friendshipId,
    this.friendshipStatus,
    this.reRequestAfter,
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

  /// Friend request attached to this notification (null for other types).
  final int? friendshipId;
  final String? friendshipStatus;
  final String? reRequestAfter;

  bool get isFriendRequest =>
      type == 'friend_request' && (friendshipStatus ?? 'pending') == 'pending';

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final friendship = asMap(json['friendship']);
    return AppNotification(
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
        friendshipId: asIntOrNull(json['friendship_id'] ?? friendship['id']),
        friendshipStatus: asStringOrNull(
          json['friendship_status'] ?? friendship['status'],
        ),
        reRequestAfter: asStringOrNull(friendship['reRequestAfter']),
      );
  }

  AppNotification copyWith({
    bool? isRead,
    bool? isSeen,
    String? friendshipStatus,
    String? reRequestAfter,
  }) => AppNotification(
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
        friendshipId: friendshipId,
        friendshipStatus: friendshipStatus ?? this.friendshipStatus,
        reRequestAfter: reRequestAfter ?? this.reRequestAfter,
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
      case 'friend_request':
        if (friendshipStatus == 'accepted') return 'is now your friend';
        if (friendshipStatus == 'rejected') {
          return 'sent you a friend request · declined';
        }
        return 'sent you a friend request';
      case 'friend_accepted':
        return 'accepted your friend request';
      case 'friend_rejected': {
        final date = formatReRequestDate(reRequestAfter);
        return date == null
            ? 'rejected your friend request'
            : 'rejected your friend request. You can request again on $date';
      }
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
