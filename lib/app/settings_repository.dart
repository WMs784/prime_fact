import 'package:prime_fact/format/number_style.dart';
import 'package:prime_fact/shared/load_result.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// アプリの表示設定の保存先。`load*` は例外を投げない。
abstract interface class SettingsRepository {
  /// ホームに「今日の素因数分解」を表示するか。未設定なら表示する（`Loaded(true)`）。
  Future<LoadResult<bool>> loadShowDaily();

  Future<void> saveShowDaily(bool value);

  /// 数の表示形式。未設定・知らない形式なら [NumberStyle.plain]。
  Future<LoadResult<NumberStyle>> loadNumberStyle();

  Future<void> saveNumberStyle(NumberStyle style);
}

/// `shared_preferences` に保存する [SettingsRepository]。
class PrefsSettingsRepository implements SettingsRepository {
  /// [prefs] は保存先の取り方（本番は `SharedPreferences.getInstance`）。
  new(this._prefs);

  final Future<SharedPreferences> Function() _prefs;

  static const _showDailyKey = 'show_daily_challenge';
  static const _numberStyleKey = 'number_style';

  /// 保存先を開き、[read] で値を読む。[read] の失敗（型の違う値など）は [Corrupted]。
  Future<LoadResult<T>> _load<T>(T Function(SharedPreferences) read) async {
    final SharedPreferences prefs;
    try {
      prefs = await _prefs();
    } catch (_) {
      return const Unavailable();
    }
    try {
      return Loaded(read(prefs));
    } catch (_) {
      return const Corrupted();
    }
  }

  @override
  Future<LoadResult<bool>> loadShowDaily() =>
      _load((prefs) => prefs.getBool(_showDailyKey) ?? true);

  @override
  Future<void> saveShowDaily(bool value) async {
    final prefs = await _prefs();
    await prefs.setBool(_showDailyKey, value);
  }

  @override
  Future<LoadResult<NumberStyle>> loadNumberStyle() =>
      _load((prefs) => NumberStyle.fromName(prefs.getString(_numberStyleKey)));

  @override
  Future<void> saveNumberStyle(NumberStyle style) async {
    final prefs = await _prefs();
    await prefs.setString(_numberStyleKey, style.name);
  }
}
