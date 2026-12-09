import 'package:get/get.dart';

/// Returns the controller registered under [T] (optionally with a [tag]) or
/// creates it with [builder]. Keeps page controllers stable across rebuilds
/// instead of replacing them on every `build()`.
T ensurePut<T>(T Function() builder, {String? tag}) {
  if (Get.isRegistered<T>(tag: tag)) return Get.find<T>(tag: tag);
  return Get.put<T>(builder(), tag: tag);
}
