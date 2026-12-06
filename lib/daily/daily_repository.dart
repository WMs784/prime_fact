import 'dart:convert';

import 'package:prime_fact/daily/daily_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 「今日の素因数分解」の日ごとの記録の保存先。
abstract interface class DailyRepository {
  /// 出題日 [dateKey]（`yyyyMMdd`）の記録。未開始・破損していれば null。
  Future<DailyProgress?> load(int dateKey);

  /// 保存されている全日の記録（出題日 `yyyyMMdd` → 進行状況）。破損した日は含めない。
  Future<Map<int, DailyProgress>> loadAll();

  Future<void> save(int dateKey, DailyProgress progress);
}

/// `shared_preferences` に、日ごとのキー `daily_<yyyyMMdd>` で保存する [DailyRepository]。
class PrefsDailyRepository implements DailyRepository {
  /// [prefs] は保存先の取り方（本番は `SharedPreferences.getInstance`）。
  new(this._prefs);

  final Future<SharedPreferences> Function() _prefs;

  static String _key(int dateKey) => 'daily_$dateKey';
  static final _keyPattern = RegExp(r'^daily_(\d{8})$');

  /// 破損している（文字列でない・JSON として読めない）記録は null にする。
  static DailyProgress? _read(SharedPreferences prefs, String key) {
    try {
      // 文字列以外が入っていると getString が TypeError を投げるので、破損として扱う
      final raw = prefs.getString(key);
      if (raw == null) return null;
      return DailyProgress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<DailyProgress?> load(int dateKey) async {
    final prefs = await _prefs();
    return _read(prefs, _key(dateKey));
  }

  @override
  Future<Map<int, DailyProgress>> loadAll() async {
    final prefs = await _prefs();
    final result = <int, DailyProgress>{};
    for (final key in prefs.getKeys()) {
      final match = _keyPattern.firstMatch(key);
      if (match == null) continue;
      final progress = _read(prefs, key);
      if (progress != null) result[int.parse(match.group(1)!)] = progress;
    }
    return result;
  }

  @override
  Future<void> save(int dateKey, DailyProgress progress) async {
    final prefs = await _prefs();
    await prefs.setString(_key(dateKey), jsonEncode(progress.toJson()));
  }
}
