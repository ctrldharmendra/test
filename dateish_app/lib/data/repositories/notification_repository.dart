import '../../core/network/api_client.dart';
import '../models/json_utils.dart';
import '../models/notification_model.dart';
import '../models/user_models.dart';

/// Notifications endpoints.
class NotificationRepository {
  NotificationRepository(this._api);

  final ApiClient _api;

  /// GET /api/notifications
  Future<List<AppNotification>> list() async {
    final data = await _api.get('/api/notifications');
    return asMapList(data['notifications']).map(AppNotification.fromJson).toList();
  }

  /// PATCH /api/notifications/:id — marks a single notification read + seen.
  Future<void> markRead(int id) => _api.patch('/api/notifications/$id');

  /// PATCH /api/notifications/read-all
  Future<void> markAllRead() => _api.patch('/api/notifications/read-all');

  /// PATCH /api/notifications/seen-all
  Future<void> markAllSeen() => _api.patch('/api/notifications/seen-all');
}

/// Search history endpoints (/api/search).
class SearchHistoryRepository {
  SearchHistoryRepository(this._api);

  final ApiClient _api;

  Future<List<SearchHistoryEntry>> list() async {
    final data = await _api.get('/api/search');
    return asMapList(data['data']).map(SearchHistoryEntry.fromJson).toList();
  }

  Future<void> add(String search) async {
    await _api.post('/api/search', body: {'search': search});
  }

  /// Soft-deletes every history row of the logged-in user.
  Future<void> clearAll() => _api.patch('/api/search');

  /// Soft-deletes a single history row.
  Future<void> removeOne(int id) => _api.patch('/api/search/$id');
}

/// Settings endpoints.
class SettingsRepository {
  SettingsRepository(this._api);

  final ApiClient _api;

  /// GET /api/settings/is_profile_view_notify
  Future<bool> profileViewNotify() async {
    final data = await _api.get('/api/settings/is_profile_view_notify');
    final rows = asMapList(data['data']);
    if (rows.isEmpty) return false;
    return asBool(rows.first['is_profile_view_notify']);
  }

  /// PATCH /api/settings/is_profile_view_notify — toggles the flag server side.
  Future<bool> toggleProfileViewNotify() async {
    final data = await _api.patch('/api/settings/is_profile_view_notify');
    return asBool(data['success']);
  }

  /// GET /api/settings/privacy — private profile + per-field hide flags.
  Future<PrivacySettings> privacy() async {
    final data = await _api.get('/api/settings/privacy');
    return PrivacySettings.fromJson(data);
  }

  /// PUT /api/settings/privacy — saves the whole privacy block at once.
  Future<PrivacySettings> savePrivacy(PrivacySettings settings) async {
    final data = await _api.put(
      '/api/settings/privacy',
      body: settings.toJson(),
    );
    return PrivacySettings.fromJson(data);
  }

  /// GET /api/settings/is_last_seen_visible
  Future<bool> lastSeenVisible() async {
    final data = await _api.get('/api/settings/is_last_seen_visible');
    return asBool(data['isLastSeenVisible']);
  }

  /// PATCH /api/settings/is_last_seen_visible
  Future<bool> setLastSeenVisible(bool visible) async {
    final data = await _api.patch(
      '/api/settings/is_last_seen_visible',
      body: {'isLastSeenVisible': visible},
    );
    return asBool(data['isLastSeenVisible']);
  }
}

/// Location helpers backed by LocationIQ through the backend.
class LocationRepository {
  LocationRepository(this._api);

  final ApiClient _api;

  /// GET /api/location/search?query=...
  Future<List<LocationResult>> search(String query) async {
    if (query.trim().length < 3) return const [];
    final rows = await _api.getList(
      '/api/location/search',
      query: {'query': query.trim()},
    );
    return rows.map(LocationResult.fromJson).toList();
  }

  /// GET /api/location/reverse?lat=&lon=
  Future<String?> reverse(double latitude, double longitude) async {
    final data = await _api.get(
      '/api/location/reverse',
      query: {'lat': latitude, 'lon': longitude},
    );
    return asStringOrNull(data['displayName']);
  }
}
