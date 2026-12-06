import 'dart:convert';

import 'package:prime_fact/history/history_entry.dart';
import 'package:prime_fact/shared/load_result.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 計算の履歴の保存先。
abstract interface class HistoryRepository {
  /// 保存済みの履歴（古い順）。何も保存されていなければ空。例外は投げない。
  Future<LoadResult<List<HistoryEntry>>> load();

  Future<void> save(List<HistoryEntry> history);
}

/// `shared_preferences` に保存する [HistoryRepository]。
class PrefsHistoryRepository implements HistoryRepository {
  /// [prefs] は保存先の取り方（本番は `SharedPreferences.getInstance`）。
  new(this._prefs);

  final Future<SharedPreferences> Function() _prefs;

  static const _key = 'calculation_history';

  @override
  Future<LoadResult<List<HistoryEntry>>> load() async {
    final SharedPreferences prefs;
    try {
      prefs = await _prefs();
    } catch (_) {
      return const Unavailable();
    }
    try {
      final raw = prefs.getString(_key);
      if (raw == null) return const Loaded([]);
      final list = jsonDecode(raw) as List<dynamic>;
      return Loaded(
        list
            .map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
    } catch (_) {
      return const Corrupted();
    }
  }

  @override
  Future<void> save(List<HistoryEntry> history) async {
    final prefs = await _prefs();
    final encoded = jsonEncode(history.map((e) => e.toJson()).toList());
    await prefs.setString(_key, encoded);
  }
}
