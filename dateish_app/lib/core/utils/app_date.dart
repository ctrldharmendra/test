import 'package:intl/intl.dart';

/// Date helpers that reproduce the web's `formatPostDate`, notification time
/// and chat timestamp formatting exactly.
class AppDate {
  AppDate._();

  static final RegExp _zoneSuffix = RegExp(r'(Z|[+-]\d{2}:?\d{2})$');

  static DateTime? _parse(String? value) {
    if (value == null || value.isEmpty) return null;

    final raw = value.trim();
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;

    // Every timestamp the backend produces is UTC. Values that arrive without
    // a zone designator (a raw MySQL "2026-12-10 15:30:00", for example) were
    // being read as device-local time, which showed chats one UTC offset away
    // from the real time. Reinterpret those as UTC before converting.
    if (_zoneSuffix.hasMatch(raw)) return parsed.toLocal();

    return DateTime.utc(
      parsed.year,
      parsed.month,
      parsed.day,
      parsed.hour,
      parsed.minute,
      parsed.second,
      parsed.millisecond,
      parsed.microsecond,
    ).toLocal();
  }

  /// "Just now", "5m ago", "3h ago", "2d ago", else "12 Sep 2026".
  static String relativePostDate(String? value) {
    final created = _parse(value);
    if (created == null) return '';

    final diff = DateTime.now().difference(created);
    final seconds = diff.inSeconds < 0 ? 0 : diff.inSeconds;
    final minutes = seconds ~/ 60;
    final hours = minutes ~/ 60;
    final days = hours ~/ 24;

    if (seconds < 60) return 'Just now';
    if (minutes < 60) return '${minutes}m ago';
    if (hours < 24) return '${hours}h ago';
    if (days < 7) return '${days}d ago';
    return DateFormat('d MMM yyyy').format(created);
  }

  /// "Just now", "12m", "3h", "Yesterday", "4d", else "Sep 12".
  static String notificationTime(String? value) {
    final created = _parse(value);
    if (created == null) return '';

    final diff = DateTime.now().difference(created);
    if (diff.inSeconds < 60) return 'Just now';

    final minutes = diff.inMinutes;
    if (minutes < 60) return '${minutes}m';

    final hours = diff.inMinutes ~/ 60;
    if (hours < 24) return '${hours}h';

    final days = diff.inHours ~/ 24;
    if (days == 1) return 'Yesterday';
    if (days < 7) return '${days}d';

    return DateFormat('MMM d').format(created);
  }

  /// Presence line under a name: "Last seen just now", "Last seen 12m ago",
  /// "Last seen yesterday", "Last seen on Sep 12". Empty when the backend hid
  /// the timestamp (the user, or the viewer, turned last seen off).
  static String lastSeenLabel(String? value) {
    final seen = _parse(value);
    if (seen == null) return '';

    final diff = DateTime.now().difference(seen);
    final seconds = diff.inSeconds < 0 ? 0 : diff.inSeconds;
    if (seconds < 60) return 'Last seen just now';

    final minutes = seconds ~/ 60;
    if (minutes < 60) return 'Last seen ${minutes}m ago';

    final hours = minutes ~/ 60;
    if (hours < 24) return 'Last seen ${hours}h ago';

    final days = hours ~/ 24;
    if (days == 1) return 'Last seen yesterday';
    if (days < 7) return 'Last seen ${days}d ago';

    return 'Last seen on ${DateFormat('MMM d').format(seen)}';
  }

  /// "9:41 PM" like the chat bubbles.
  static String messageTime(String? value) {
    final created = _parse(value);
    if (created == null) return '';
    return DateFormat('h:mm a').format(created);
  }

  /// "Sep 12, 2026" for the profile cards.
  static String longDate(String? value) {
    final created = _parse(value);
    if (created == null) return '';
    return DateFormat('MMM d, yyyy').format(created);
  }

  /// yyyy-MM-dd for the signup date-of-birth field.
  static String apiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
}
