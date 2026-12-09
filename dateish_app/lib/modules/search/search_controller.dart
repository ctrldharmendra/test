import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../data/models/user_models.dart';
import '../../data/repositories/discover_repository.dart';
import '../../data/repositories/notification_repository.dart';

class PeopleSearchController extends GetxController {
  PeopleSearchController(this._discover, this._history);

  final DiscoverRepository _discover;
  final SearchHistoryRepository _history;

  final TextEditingController queryController = TextEditingController();

  final RxString query = ''.obs;
  final RxList<SearchUser> results = <SearchUser>[].obs;
  final RxList<SearchHistoryEntry> historyEntries = <SearchHistoryEntry>[].obs;
  final RxBool searching = false.obs;
  final RxString error = ''.obs;

  Timer? _debounce;

  @override
  void onInit() {
    super.onInit();
    loadHistory();
  }

  @override
  void onClose() {
    _debounce?.cancel();
    queryController.dispose();
    super.onClose();
  }

  Future<void> loadHistory() async {
    try {
      final list = await _history.list();
      historyEntries.assignAll(list);
    } catch (_) {
      // History is best-effort.
    }
  }

  void onQueryChanged(String value) {
    query.value = value;
    _debounce?.cancel();

    if (value.trim().length < 2) {
      results.clear();
      searching.value = false;
      error.value = '';
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 380), () {
      search(value);
    });
  }

  Future<void> search(String value) async {
    final term = value.trim();
    if (term.length < 2) return;

    searching.value = true;
    error.value = '';
    try {
      final payload = await _discover.searchUsers(term);
      if (query.value.trim() != term) return;
      results.assignAll(payload.users);
    } on ApiException catch (exception) {
      error.value = exception.message;
    } catch (_) {
      error.value = 'Search failed';
    } finally {
      searching.value = false;
    }
  }

  Future<void> commit(String value) async {
    final term = value.trim();
    if (term.isEmpty) return;
    try {
      await _history.add(term);
      await loadHistory();
    } catch (_) {
      // Ignored: the search itself already ran.
    }
  }

  void useHistory(SearchHistoryEntry entry) {
    queryController.text = entry.data;
    queryController.selection = TextSelection.fromPosition(
      TextPosition(offset: entry.data.length),
    );
    onQueryChanged(entry.data);
    search(entry.data);
  }

  Future<void> removeHistory(int id) async {
    historyEntries.removeWhere((entry) => entry.id == id);
    try {
      await _history.removeOne(id);
    } catch (_) {}
  }

  Future<void> clearHistory() async {
    historyEntries.clear();
    try {
      await _history.clearAll();
    } catch (_) {}
  }

  void clearQuery() {
    queryController.clear();
    onQueryChanged('');
  }
}
