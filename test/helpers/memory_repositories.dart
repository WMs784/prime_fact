import 'package:prime_fact/app/settings_repository.dart';
import 'package:prime_fact/daily/daily_progress.dart';
import 'package:prime_fact/daily/daily_repository.dart';
import 'package:prime_fact/format/number_style.dart';

/// メモリに保存する [DailyRepository]。テストのフェイクは、必要なメソッドだけ上書きする。
class MemoryDailyRepository implements DailyRepository {
  final records = <int, DailyProgress>{};

  @override
  Future<DailyProgress?> load(int dateKey) async => records[dateKey];

  @override
  Future<Map<int, DailyProgress>> loadAll() async => Map.of(records);

  @override
  Future<void> save(int dateKey, DailyProgress progress) async =>
      records[dateKey] = progress;
}

/// メモリに保存する [SettingsRepository]。テストのフェイクは、必要なメソッドだけ上書きする。
class MemorySettingsRepository implements SettingsRepository {
  bool showDaily = true;
  NumberStyle numberStyle = NumberStyle.plain;

  @override
  Future<bool> loadShowDaily() async => showDaily;

  @override
  Future<void> saveShowDaily(bool value) async => showDaily = value;

  @override
  Future<NumberStyle> loadNumberStyle() async => numberStyle;

  @override
  Future<void> saveNumberStyle(NumberStyle style) async => numberStyle = style;
}
