// Web には Isolate がないので、VM でだけ走らせる（`flutter test --platform chrome` では飛ばす）
@TestOn('vm')
library;

import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_fact/calculator/factorization.dart';
import 'package:prime_fact/calculator/judge.dart';
import 'package:prime_fact/calculator/judge_isolate.dart';

/// 比べやすい形（n と記法）にする。
(BigInt, String) _key(Factorization f) => (f.n, f.notation);

/// 結果もエラーも送らずに終わる Isolate の入口（異常終了の代わり）。
void _silentEntry((SendPort, BigInt) args) {}

void main() {
  test('Factorization survives the real compute isolate round trip', () async {
    final result = await compute(factorizeSync, BigInt.from(12));
    expect(_key(result), (BigInt.from(12), '2^2x3'));
  });

  group('factorizeInIsolate', () {
    test('gives the same result as factorizeSync', () async {
      final n = BigInt.parse('1000000007000000063');
      expect(
        _key(await factorizeInIsolate(n, CancelToken())),
        _key(factorizeSync(n)),
      );
    });

    test('kills the isolate and throws when cancelled', () async {
      final heavy =
          BigInt.parse('99999999999971') * BigInt.parse('99999999999973');
      final token = CancelToken();
      Timer(const Duration(milliseconds: 50), token.cancel);
      await expectLater(
        factorizeInIsolate(heavy, token),
        throwsA(isA<CancelledException>()),
      );
    });

    test('fails instead of hanging when the isolate exits silently', () async {
      await expectLater(
        factorizeInIsolate(BigInt.from(12), CancelToken(), entry: _silentEntry),
        throwsA(isA<StateError>()),
      );
    });

    test('an already cancelled token never starts', () async {
      final token = CancelToken()..cancel();
      await expectLater(
        factorizeInIsolate(BigInt.from(12), token),
        throwsA(isA<CancelledException>()),
      );
    });
  });
}
