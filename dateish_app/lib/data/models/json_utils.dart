/// Small, forgiving converters. The backend mixes MySQL types (decimal strings,
/// numbers, nulls) between routes, so every parser goes through these.
int asInt(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is bool) return value ? 1 : 0;
  return int.tryParse('${value ?? ''}') ?? fallback;
}

int? asIntOrNull(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse('$value');
}

double? asDoubleOrNull(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}

String asString(Object? value, [String fallback = '']) {
  if (value == null) return fallback;
  final text = '$value';
  return text == 'null' ? fallback : text;
}

String? asStringOrNull(Object? value) {
  if (value == null) return null;
  final text = '$value';
  if (text == 'null' || text.isEmpty) return null;
  return text;
}

bool asBool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final text = '${value ?? ''}'.toLowerCase();
  return text == 'true' || text == '1';
}

Map<String, dynamic> asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

List<Map<String, dynamic>> asMapList(Object? value) {
  if (value is! List) return const [];
  return value.whereType<Map>().map((e) => asMap(e)).toList();
}
