import 'dart:convert';

import 'package:prime_fact/history/history_entry.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 計算の履歴の保存先。
abstract interface class HistoryRepository {
  /// 保存済みの履歴を読む。保存データが壊れている場合は空にする（上書きしてよい）。
  /// ストレージ自体にアクセスできない場合は例外を投げる（呼び出し側は上書き保存を控えること）。
  Future<List<HistoryEntry>> load();

  Future<void> save(List<HistoryEntry> history);
}

/// `shared_preferences` に保存する [HistoryRepository]。
class PrefsHistoryRepository implements HistoryRepository {
  /// [prefs] は保存先の取り方（本番は `SharedPreferences.getInstance`）。
  new(this._prefs);

  final Future<SharedPreferences> Function() _prefs;

  static const _key = 'calculation_history';

  @override
  Future<List<HistoryEntry>> load() async {
    final prefs = await _prefs();
    try {
      final raw = prefs.getString(_key);
      if (raw == null) return [];
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> save(List<HistoryEntry> history) async {
    final prefs = await _prefs();
    final encoded = jsonEncode(history.map((e) => e.toJson()).toList());
    await prefs.setString(_key, encoded);
  }
}
