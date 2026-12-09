import 'package:intl/intl.dart';

/// Date helpers that reproduce the web's `formatPostDate`, notification time
/// and chat timestamp formatting exactly.
class AppDate {
  AppDate._();

  static DateTime? _parse(String? value) {
    if (value == null || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toLocal();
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
