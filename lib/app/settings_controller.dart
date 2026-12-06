import 'package:flutter/foundation.dart';
import 'package:prime_fact/app/settings_repository.dart';
import 'package:prime_fact/format/number_style.dart';
import 'package:prime_fact/shared/best_effort.dart';
import 'package:prime_fact/shared/load_result.dart';

/// 保存された設定値。読み込みが終わる前に利用者が変えたら、その操作を優先する。
class _Setting<T> {
  new(this.fallback);

  /// 読み込み前・読めなかったときの値。
  final T fallback;

  /// 読み込み済み、または利用者が設定した値（利用者の操作は直接代入する）。
  /// null は読み込み中で、まだ操作もされていない。
  T? value;

  T get orFallback => value ?? fallback;

  /// 保存されていた値を反映する。すでに値があれば（読み込み前に操作されていれば）何もしない。
  /// 読めなければ既定値にする（設定は付加的なので、壊れていても保存先に触れなくても続ける）。
  void loaded(LoadResult<T> result) => value ??= switch (result) {
    Loaded(:final value) => value,
    Corrupted() || Unavailable() => fallback,
  };
}

/// 表示設定の状態。読み込み・変更・保存を持ち、Widget には依存しない。
///
/// 保存の失敗は [bestEffort] の方針で握りつぶし、この起動中の設定は保つ。
class SettingsController extends ChangeNotifier {
  new({required this.repository});

  final SettingsRepository repository;

  final _showDaily = _Setting<bool>(true);
  final _numberStyle = _Setting<NumberStyle>(NumberStyle.plain);
  bool _disposed = false;

  /// ホームに「今日の素因数分解」を出すか。null は読み込み中
  /// （読み込み前に一瞬バナーが出ないよう、画面は隠す）。
  bool? get showDaily => _showDaily.value;

  /// ドロワーのスイッチに出す値（読み込み中は既定値）。
  bool get showDailyOrDefault => _showDaily.orFallback;

  /// 数の表示形式（読み込み中は既定値）。
  NumberStyle get numberStyle => _numberStyle.orFallback;

  /// 設定を読む。読み込みの完了を待たずに変えてよい（その操作を優先する）。
  Future<void> load() => Future.wait([
    repository.loadShowDaily().then((result) {
      _showDaily.loaded(result);
      _notify();
    }),
    repository.loadNumberStyle().then((result) {
      _numberStyle.loaded(result);
      _notify();
    }),
  ]);

  Future<void> setShowDaily(bool value) async {
    _showDaily.value = value;
    _notify();
    await bestEffort(() => repository.saveShowDaily(value));
  }

  Future<void> setNumberStyle(NumberStyle style) async {
    _numberStyle.value = style;
    _notify();
    await bestEffort(() => repository.saveNumberStyle(style));
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
