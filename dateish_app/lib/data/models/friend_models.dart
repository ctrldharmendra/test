import 'json_utils.dart';

/// Friendship between the logged-in user and the profile being viewed.
///
/// `status` is one of `none`, `pending_sent`, `pending_received`, `accepted`
/// or `rejected`, matching `friendshipState()` on the backend.
class FriendshipState {
  const FriendshipState({
    this.status = 'none',
    this.friendshipId,
    this.isRequester = false,
    this.reRequestAfter,
    this.canReRequest = false,
    this.daysRemaining = 0,
    this.cooldownDays,
  });

  final String status;
  final int? friendshipId;

  /// True when the logged-in user is the one who sent the request.
  final bool isRequester;

  /// When a rejected requester may ask again (null = no cooldown recorded).
  final String? reRequestAfter;

  /// Whether a new request is currently allowed after a rejection.
  final bool canReRequest;
  final int daysRemaining;

  /// Days chosen by the rejecter, echoed by the respond endpoint.
  final int? cooldownDays;

  bool get isNone => status == 'none';
  bool get isPendingSent => status == 'pending_sent';
  bool get isPendingReceived => status == 'pending_received';
  bool get isAccepted => status == 'accepted';
  bool get isRejected => status == 'rejected';

  /// True while a rejection still blocks a new request.
  bool get isLocked => isRejected && !canReRequest;

  factory FriendshipState.fromJson(Map<String, dynamic> json) {
    if (json.isEmpty) return const FriendshipState();
    return FriendshipState(
      status: asString(json['status'], 'none'),
      friendshipId: asIntOrNull(json['friendshipId'] ?? json['id']),
      isRequester: asBool(json['isRequester']),
      reRequestAfter: asStringOrNull(json['reRequestAfter']),
      canReRequest: asBool(json['canReRequest']),
      daysRemaining: asInt(json['daysRemaining']),
      cooldownDays: asIntOrNull(json['cooldownDays']),
    );
  }
}
