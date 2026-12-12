import 'json_utils.dart';

/// Logged-in user (POST /api/auth/login, GET /api/auth/authme).
class SessionUser {
  const SessionUser({
    required this.id,
    required this.username,
    required this.fullName,
    required this.email,
    required this.gender,
    required this.dob,
    required this.image,
    required this.isProfileViewNotify,
    required this.isOnlineStatusVisible,
    this.googleId,
  });

  final int id;
  final String username;
  final String fullName;
  final String email;
  final String gender;
  final String? dob;
  final String image;
  final bool isProfileViewNotify;
  final bool isOnlineStatusVisible;
  final String? googleId;

  factory SessionUser.fromJson(Map<String, dynamic> json) => SessionUser(
    id: asInt(json['id']),
    username: asString(json['username']),
    fullName: asString(json['fullname']),
    email: asString(json['email']),
    gender: asString(json['gender']),
    dob: asStringOrNull(json['dob']),
    image: asString(json['dp']),
    isProfileViewNotify: asBool(json['is_profile_view_notify']),
    isOnlineStatusVisible: asBool(json['is_online_status_visible']),
    googleId: asStringOrNull(json['google_id']),
  );

  /// Same shape the backend returns, so the cached copy can be parsed back
  /// with [SessionUser.fromJson] on a cold start.
  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'fullname': fullName,
    'email': email,
    'gender': gender,
    'dob': dob,
    'dp': image,
    'is_profile_view_notify': isProfileViewNotify,
    'is_online_status_visible': isOnlineStatusVisible,
    'google_id': googleId,
  };
}

/// GET/PUT /api/settings/privacy — mirrors `user_privacy_settings` plus the
/// `is_private` flag on `users`.
class PrivacySettings {
  const PrivacySettings({
    this.isPrivate = false,
    this.hideEmail = false,
    this.hideDistance = false,
    this.hideDp = false,
    this.hidePosts = false,
    this.hideAge = false,
    this.hideDpLikes = false,
    this.hideAddress = false,
    this.hideGender = false,
    this.hideFromExplore = false,
    this.hidePostsFromFeed = false,
  });

  final bool isPrivate;
  final bool hideEmail;
  final bool hideDistance;
  final bool hideDp;
  final bool hidePosts;
  final bool hideAge;
  final bool hideDpLikes;
  final bool hideAddress;
  final bool hideGender;
  final bool hideFromExplore;
  final bool hidePostsFromFeed;

  factory PrivacySettings.fromJson(Map<String, dynamic> json) {
    final privacy = asMap(json['privacy']);
    return PrivacySettings(
      isPrivate: asBool(json['isPrivate']),
      hideEmail: asBool(privacy['hideEmail']),
      hideDistance: asBool(privacy['hideDistance']),
      hideDp: asBool(privacy['hideDp']),
      hidePosts: asBool(privacy['hidePosts']),
      hideAge: asBool(privacy['hideAge']),
      hideDpLikes: asBool(privacy['hideDpLikes']),
      hideAddress: asBool(privacy['hideAddress']),
      hideGender: asBool(privacy['hideGender']),
      hideFromExplore: asBool(privacy['hideFromExplore']),
      hidePostsFromFeed: asBool(privacy['hidePostsFromFeed']),
    );
  }

  PrivacySettings copyWith({
    bool? isPrivate,
    bool? hideEmail,
    bool? hideDistance,
    bool? hideDp,
    bool? hidePosts,
    bool? hideAge,
    bool? hideDpLikes,
    bool? hideAddress,
    bool? hideGender,
    bool? hideFromExplore,
    bool? hidePostsFromFeed,
  }) => PrivacySettings(
    isPrivate: isPrivate ?? this.isPrivate,
    hideEmail: hideEmail ?? this.hideEmail,
    hideDistance: hideDistance ?? this.hideDistance,
    hideDp: hideDp ?? this.hideDp,
    hidePosts: hidePosts ?? this.hidePosts,
    hideAge: hideAge ?? this.hideAge,
    hideDpLikes: hideDpLikes ?? this.hideDpLikes,
    hideAddress: hideAddress ?? this.hideAddress,
    hideGender: hideGender ?? this.hideGender,
    hideFromExplore: hideFromExplore ?? this.hideFromExplore,
    hidePostsFromFeed: hidePostsFromFeed ?? this.hidePostsFromFeed,
  );

  Map<String, dynamic> toJson() => {
    'isPrivate': isPrivate,
    'privacy': {
      'hideEmail': hideEmail,
      'hideDistance': hideDistance,
      'hideDp': hideDp,
      'hidePosts': hidePosts,
      'hideAge': hideAge,
      'hideDpLikes': hideDpLikes,
      'hideAddress': hideAddress,
      'hideGender': hideGender,
      'hideFromExplore': hideFromExplore,
      'hidePostsFromFeed': hidePostsFromFeed,
    },
  };
}

/// Minimal author block attached to posts / conversations.
class UserSummary {
  const UserSummary({
    required this.id,
    required this.username,
    required this.fullName,
    required this.image,
  });

  final int id;
  final String username;
  final String fullName;
  final String image;

  factory UserSummary.fromJson(Map<String, dynamic> json) => UserSummary(
    id: asInt(json['id'] ?? json['userId']),
    username: asString(json['username']),
    fullName: asString(json['fullName'] ?? json['fullname']),
    image: asString(json['image'] ?? json['dp']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'fullName': fullName,
    'image': image,
  };
}

/// Card shown on the explore screen (GET /api/explore).
class ExploreUser {
  const ExploreUser({
    required this.id,
    required this.username,
    required this.fullName,
    required this.gender,
    required this.age,
    required this.isOnline,
    required this.distance,
    required this.image,
    required this.dpLikeCount,
    required this.dpLikedByMe,
    required this.location,
    this.latitude,
    this.longitude,
  });

  final int id;
  final String username;
  final String fullName;
  final String gender;
  final int? age;
  final bool isOnline;
  final double? distance;
  final String image;
  final int dpLikeCount;
  final bool dpLikedByMe;
  final String? location;
  final double? latitude;
  final double? longitude;

  factory ExploreUser.fromJson(Map<String, dynamic> json) => ExploreUser(
    id: asInt(json['id']),
    username: asString(json['username']),
    fullName: asString(json['fullName']),
    gender: asString(json['gender']),
    age: asIntOrNull(json['age']),
    isOnline: asBool(json['isOnline']),
    distance: asDoubleOrNull(json['distance']),
    image: asString(json['image']),
    dpLikeCount: asInt(json['dpLikeCount']),
    dpLikedByMe: asBool(json['dpLikedByMe']),
    location: asStringOrNull(json['location']),
    latitude: asDoubleOrNull(json['latitude']),
    longitude: asDoubleOrNull(json['longitude']),
  );

  ExploreUser copyWith({bool? dpLikedByMe, int? dpLikeCount, bool? isOnline}) {
    return ExploreUser(
      id: id,
      username: username,
      fullName: fullName,
      gender: gender,
      age: age,
      isOnline: isOnline ?? this.isOnline,
      distance: distance,
      image: image,
      dpLikeCount: dpLikeCount ?? this.dpLikeCount,
      dpLikedByMe: dpLikedByMe ?? this.dpLikedByMe,
      location: location,
      latitude: latitude,
      longitude: longitude,
    );
  }
}

/// User detail used by /profile and /api/users/:username.
class ProfileUser {
  const ProfileUser({
    required this.id,
    required this.username,
    required this.fullName,
    required this.email,
    required this.gender,
    required this.dob,
    required this.age,
    required this.image,
    required this.location,
    required this.distance,
    required this.dpLikeCount,
    required this.dpLikedByMe,
    required this.isOnline,
    this.latitude,
    this.longitude,
    this.isPrivate = false,
    this.isRestricted = false,
    this.lastSeenAt,
  });

  final int id;
  final String username;
  final String fullName;
  final String email;
  final String gender;
  final String? dob;
  final int? age;
  final String image;
  final String? location;
  final double? distance;
  final int dpLikeCount;
  final bool dpLikedByMe;
  final bool isOnline;
  final double? latitude;
  final double? longitude;

  /// Presence fallback for offline users. Null when either user turned last
  /// seen off — the backend then withholds it.
  final String? lastSeenAt;

  /// Private accounts only accept messages from friends.
  final bool isPrivate;

  /// A private account seen by a non-friend; personal details are masked.
  final bool isRestricted;

  factory ProfileUser.fromJson(Map<String, dynamic> json) => ProfileUser(
    id: asInt(json['id']),
    username: asString(json['username']),
    fullName: asString(json['fullName']),
    email: asString(json['email']),
    gender: asString(json['gender']),
    dob: asStringOrNull(json['dob']),
    age: asIntOrNull(json['age']),
    image: asString(json['image']),
    location: asStringOrNull(json['location']),
    distance: asDoubleOrNull(json['distance']),
    dpLikeCount: asInt(json['dpLikeCount']),
    dpLikedByMe: asBool(json['dpLikedByMe']),
    isOnline: asBool(json['isOnline']),
    latitude: asDoubleOrNull(json['latitude']),
    longitude: asDoubleOrNull(json['longitude']),
    isPrivate: asBool(json['isPrivate']),
    isRestricted: asBool(json['isRestricted']),
    lastSeenAt: asStringOrNull(json['lastSeenAt'] ?? json['last_seen_at']),
  );

  ProfileUser copyWith({int? dpLikeCount, bool? dpLikedByMe, bool? isOnline}) {
    return ProfileUser(
      id: id,
      username: username,
      fullName: fullName,
      email: email,
      gender: gender,
      dob: dob,
      age: age,
      image: image,
      location: location,
      distance: distance,
      dpLikeCount: dpLikeCount ?? this.dpLikeCount,
      dpLikedByMe: dpLikedByMe ?? this.dpLikedByMe,
      isOnline: isOnline ?? this.isOnline,
      latitude: latitude,
      longitude: longitude,
      isPrivate: isPrivate,
      isRestricted: isRestricted,
      lastSeenAt: lastSeenAt,
    );
  }
}

/// Row in the people search results (GET /api/users/search).
class SearchUser {
  const SearchUser({
    required this.id,
    required this.username,
    required this.fullName,
    required this.image,
    required this.dob,
    required this.gender,
    required this.isOnline,
  });

  final int id;
  final String username;
  final String fullName;
  final String image;
  final String? dob;
  final String gender;
  final bool isOnline;

  factory SearchUser.fromJson(Map<String, dynamic> json) => SearchUser(
    id: asInt(json['id']),
    username: asString(json['username']),
    fullName: asString(json['fullName']),
    image: asString(json['image']),
    dob: asStringOrNull(json['dob']),
    gender: asString(json['gender']),
    isOnline: asBool(json['isOnline']),
  );
}

/// One entry of the search history (GET /api/search).
class SearchHistoryEntry {
  const SearchHistoryEntry({required this.id, required this.data});

  final int id;
  final String data;

  factory SearchHistoryEntry.fromJson(Map<String, dynamic> json) =>
      SearchHistoryEntry(id: asInt(json['id']), data: asString(json['data']));
}
