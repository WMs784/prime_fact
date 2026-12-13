import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'package:prime_fact/calculator/factorization.dart';
import 'package:prime_fact/calculator/judge.dart';

void _entry((SendPort, BigInt) args) => args.$1.send(factorizeSync(args.$2));

/// `factorizeSync` を別 Isolate で実行する。[token] が中止されたら Isolate を止めて
/// [CancelledException] を投げる。Web では Isolate が使えないので `factorizeAsync` を使うこと。
///
/// Isolate が結果もエラーも送らずに終了したとき（メモリ不足など）は [StateError] を投げる。
/// [entry] はテスト用に差し替える。
Future<Factorization> factorizeInIsolate(
  BigInt n,
  CancelToken token, {
  @visibleForTesting void Function((SendPort, BigInt)) entry = _entry,
}) async {
  if (token.isCancelled) throw const CancelledException();
  final result = ReceivePort();
  final errors = ReceivePort();
  final exit = ReceivePort();
  final isolate = await Isolate.spawn(
    entry,
    (result.sendPort, n),
    onError: errors.sendPort,
    onExit: exit.sendPort,
  );
  final done = Completer<Factorization>();
  result.listen((m) {
    if (!done.isCompleted) done.complete(m as Factorization);
  });
  errors.listen((e) {
    if (!done.isCompleted) done.completeError(StateError('isolate failed: $e'));
  });
  exit.listen((_) {
    // 正常終了でも通知は来る。メッセージは送信順に届くので、結果が先に処理される。
    // それでも完了していなければ、結果を送らずに終了したことになる
    scheduleMicrotask(() {
      if (!done.isCompleted) {
        done.completeError(StateError('isolate exited without a result'));
      }
    });
  });
  unawaited(
    token.whenCancelled.then((_) {
      if (!done.isCompleted) done.completeError(const CancelledException());
    }),
  );
  try {
    return await done.future;
  } finally {
    isolate.kill(priority: Isolate.immediate);
    result.close();
    errors.close();
    exit.close();
  }
}
