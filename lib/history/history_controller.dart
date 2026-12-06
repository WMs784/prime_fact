import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:prime_fact/calculator/factorization.dart';
import 'package:prime_fact/history/history_entry.dart';
import 'package:prime_fact/history/history_repository.dart';
import 'package:prime_fact/shared/best_effort.dart';
import 'package:prime_fact/shared/load_result.dart';

/// 計算の履歴の状態。読み込み・追加・保存を持ち、Widget には依存しない。
///
/// 保存の失敗は [bestEffort] の方針で握りつぶし、この起動中の履歴は保つ。
class HistoryController extends ChangeNotifier {
  new({required this.repository, required this.now});

  final HistoryRepository repository;

  /// 履歴に残す計算時刻の取り方。
  final DateTime Function() now;

  final _history = <HistoryEntry>[];

  /// 読み込み。[load] より前に [add] を呼ぶのは誤り（保存済みの履歴を上書きし得る）。
  late final Future<void> _loaded;

  /// 保存先に触れなかったとき true。保存済みの履歴を空で上書きしないよう、保存を控える。
  bool _loadFailed = false;
  bool _disposed = false;

  /// 計算の履歴（古い順）。読み込み前に追加したものは、読み込んだ履歴の後ろに続く。
  List<HistoryEntry> get history => UnmodifiableListView(_history);

  /// 保存済みの履歴を読む。読み込みの完了を待たずに [add] してよい。
  Future<void> load() => _loaded = _load();

  Future<void> _load() async {
    switch (await repository.load()) {
      case Loaded(value: final list):
        // 読み込み完了前に追加された履歴を失わないよう、後ろに連結する
        _history.insertAll(0, list);
        _notify();
      case Corrupted():
        // 壊れた履歴は読めないので、空から始めて上書きする
        break;
      case Unavailable():
        // 読めなくても、この起動中の履歴は使える。保存済みの履歴が残っているかもしれないので、
        // 空で上書きしないよう保存はしない
        _loadFailed = true;
    }
  }

  /// 計算結果 [result] を、いまの時刻で履歴に追加して保存する。
  Future<void> add(Factorization result) async {
    _history.add(HistoryEntry(result, timestamp: now()));
    _notify();
    // 読み込み前に保存すると、保存済みの履歴を上書きしてしまうので待つ
    await _loaded;
    if (_loadFailed) return;
    await bestEffort(() => repository.save(_history));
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
