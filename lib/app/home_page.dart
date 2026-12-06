import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:prime_fact/app/app_dependencies.dart';
import 'package:prime_fact/app/app_drawer.dart';
import 'package:prime_fact/app/settings_controller.dart';
import 'package:prime_fact/calculator/calculator_form.dart';
import 'package:prime_fact/daily/daily_banner.dart';
import 'package:prime_fact/history/history_controller.dart';
import 'package:prime_fact/l10n/app_localizations.dart';

class HomePage extends StatefulWidget {
  const new({required this.dependencies, super.key});

  /// このアプリで依存を読むのは、ここだけ。必要なものを子の Widget に引数で渡す。
  final AppDependencies dependencies;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final AppDependencies _deps = widget.dependencies;
  late final HistoryController _history = HistoryController(
    repository: _deps.historyRepository,
    now: _deps.now,
  );
  late final SettingsController _settings = SettingsController(
    repository: _deps.settingsRepository,
  );

  /// どちらが変わっても画面を作り直す（build のたびに作ると購読し直しになるので、1 つを使い回す）。
  late final Listenable _state = Listenable.merge([_history, _settings]);

  @override
  void initState() {
    super.initState();
    unawaited(_history.load());
    unawaited(_settings.load());
  }

  @override
  void dispose() {
    _history.dispose();
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _state,
    builder: (context, _) => _scaffold(context),
  );

  Widget _scaffold(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(loc.title)),
      drawer: AppDrawer(
        history: _history.history,
        showDaily: _settings.showDailyOrDefault,
        onShowDailyChanged: _settings.setShowDaily,
        numberStyle: _settings.numberStyle,
        onNumberStyleChanged: _settings.setNumberStyle,
        openUrl: _deps.openUrl,
      ),
      // AppBar がステータスバー側のインセットを処理するため、本文は上以外を保護する
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (_settings.showDaily ?? false)
              DailyBanner(
                repository: _deps.dailyRepository,
                now: _deps.now,
                share: _deps.share,
              ),
            Expanded(
              // 結果の高さに関係なく入力欄の位置が変わらないよう、上からの余白を画面の高さの割合で固定する
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: EdgeInsets.only(top: constraints.maxHeight * 0.25),
                  child: CalculatorForm(
                    calculator: _deps.calculator,
                    share: _deps.share,
                    onCalculated: _history.add,
                    numberStyle: _settings.numberStyle,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
