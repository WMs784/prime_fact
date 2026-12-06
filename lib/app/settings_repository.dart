import 'package:prime_fact/format/number_style.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// アプリの表示設定の保存先。
abstract interface class SettingsRepository {
  /// ホームに「今日の素因数分解」を表示するか。未設定・読み込み失敗時は表示する。
  Future<bool> loadShowDaily();

  Future<void> saveShowDaily(bool value);

  /// 数の表示形式。未設定・読み込み失敗時は [NumberStyle.plain]。
  Future<NumberStyle> loadNumberStyle();

  Future<void> saveNumberStyle(NumberStyle style);
}

/// `shared_preferences` に保存する [SettingsRepository]。
class PrefsSettingsRepository implements SettingsRepository {
  /// [prefs] は保存先の取り方（本番は `SharedPreferences.getInstance`）。
  new(this._prefs);

  final Future<SharedPreferences> Function() _prefs;

  static const _showDailyKey = 'show_daily_challenge';
  static const _numberStyleKey = 'number_style';

  @override
  Future<bool> loadShowDaily() async {
    try {
      final prefs = await _prefs();
      return prefs.getBool(_showDailyKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  @override
  Future<void> saveShowDaily(bool value) async {
    final prefs = await _prefs();
    await prefs.setBool(_showDailyKey, value);
  }

  @override
  Future<NumberStyle> loadNumberStyle() async {
    try {
      final prefs = await _prefs();
      return NumberStyle.fromName(prefs.getString(_numberStyleKey));
    } catch (_) {
      return NumberStyle.plain;
    }
  }

  @override
  Future<void> saveNumberStyle(NumberStyle style) async {
    final prefs = await _prefs();
    await prefs.setString(_numberStyleKey, style.name);
  }
}
