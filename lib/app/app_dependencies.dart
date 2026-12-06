import 'package:prime_fact/app/settings_repository.dart';
import 'package:prime_fact/calculator/calculator.dart';
import 'package:prime_fact/daily/daily_repository.dart';
import 'package:prime_fact/history/history_repository.dart';
import 'package:prime_fact/shared/links.dart';
import 'package:prime_fact/shared/share.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// アプリが外の世界（時計・保存先・計算・共有・URL）に触れる口をまとめたもの。
///
/// 具体的な実装を選んで組み立てる、コンポジションルート（`PrimeFactApp`）のためのもの。
/// 読んでよいのは入口の層（`main` と `HomePage`）だけで、`HomePage` が必要なものを子の
/// Widget に引数で渡す（`tool/deps/build.py` の層のルールで検査している）。
///
/// 既定は本番の実装。テストでは必要なものだけ差し替える。
class AppDependencies {
  new({
    DateTime Function()? now,
    Calculator? calculator,
    UrlOpener? openUrl,
    ResultSharer? share,
    DailyRepository? dailyRepository,
    HistoryRepository? historyRepository,
    SettingsRepository? settingsRepository,
  }) : now = now ?? DateTime.now,
       calculator = calculator ?? defaultCalculator,
       openUrl = openUrl ?? defaultUrlOpener,
       share = share ?? shareText,
       dailyRepository =
           dailyRepository ??
           PrefsDailyRepository(SharedPreferences.getInstance),
       historyRepository =
           historyRepository ??
           PrefsHistoryRepository(SharedPreferences.getInstance),
       settingsRepository =
           settingsRepository ??
           PrefsSettingsRepository(SharedPreferences.getInstance);

  /// 現在時刻（「今日の素因数分解」の日付・計時と、履歴の計算時刻）。
  final DateTime Function() now;

  /// 計算の実行。
  final Calculator calculator;

  /// 外部リンクの開き方。
  final UrlOpener openUrl;

  /// 結果の共有の仕方。
  final ResultSharer share;

  /// 保存先。既定は `shared_preferences`。
  final DailyRepository dailyRepository;
  final HistoryRepository historyRepository;
  final SettingsRepository settingsRepository;
}
