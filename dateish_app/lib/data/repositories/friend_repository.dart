import '../../core/network/api_client.dart';
import '../models/friend_models.dart';
import '../models/json_utils.dart';

/// Friend requests: send, accept, reject (with cooldown) and cancel.
class FriendRepository {
  FriendRepository(this._api);

  final ApiClient _api;

  /// POST /api/friends/request — creates or re-issues a pending request.
  Future<FriendshipState> request(int targetUserId) async {
    final data = await _api.post(
      '/api/friends/request',
      body: {'targetUserId': targetUserId},
    );
    return _friendship(data['friendship'], fallback: 'pending_sent');
  }

  /// POST /api/friends/respond — `cooldownDays` is only used on reject.
  Future<FriendshipState> respond({
    required int friendshipId,
    required String action,
    int? cooldownDays,
  }) async {
    final data = await _api.post(
      '/api/friends/respond',
      body: {
        'friendshipId': friendshipId,
        'action': action,
        if (action == 'reject' && cooldownDays != null)
          'cooldownDays': cooldownDays,
      },
    );
    return _friendship(
      data['friendship'],
      fallback: action == 'accept' ? 'accepted' : 'rejected',
    );
  }

  /// DELETE /api/friends/:id — cancels a pending request / unfriends.
  Future<void> remove(int friendshipId) =>
      _api.delete('/api/friends/$friendshipId');

  FriendshipState _friendship(Object? raw, {required String fallback}) {
    final map = asMap(raw);
    if (map.isEmpty) {
      return FriendshipState(status: fallback);
    }
    return FriendshipState(
      status: asString(map['status'], fallback),
      friendshipId: asIntOrNull(map['friendshipId'] ?? map['id']),
      isRequester: asBool(map['isRequester']),
      reRequestAfter: asStringOrNull(map['reRequestAfter']),
      canReRequest: asBool(map['canReRequest']),
      daysRemaining: asInt(map['daysRemaining']),
      cooldownDays: asIntOrNull(map['cooldownDays']),
    );
  }
}
