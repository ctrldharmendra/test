import 'dart:async';

import 'package:get/get.dart';

import '../../core/network/session_store.dart';
import '../../data/repositories/news_repository.dart';

/// App-wide unseen news counter shown on the news shortcut icons.
///
/// Kept outside the news page so the Explore and Feed app bars can show the
/// badge before the news page has ever been opened.
class NewsBadgeController extends GetxService {
  NewsBadgeController(this._repo);

  final NewsRepository _repo;

  final RxInt unseenCount = 0.obs;

  /// Bumped by every local change (decrement/reset) so a count request that
  /// was already in flight cannot restore a number the news page just cleared.
  int _generation = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  Future<void> load() async {
    if (!SessionStore.hasSession) return;

    final generation = ++_generation;
    try {
      final count = await _repo.unseenCount();
      if (generation != _generation) return;
      unseenCount.value = count;
    } catch (_) {
      // Keep the last known count; a badge must never block the UI.
    }
  }

  /// Called after a slide was marked seen, so the badge clears instantly
  /// instead of waiting for (or being overwritten by) a count request.
  void decrement() {
    _generation += 1;
    if (unseenCount.value > 0) unseenCount.value -= 1;
  }

  void reset() {
    _generation += 1;
    unseenCount.value = 0;
  }
}
