import 'package:flutter_test/flutter_test.dart';
import 'package:prime_fact/shared/load_result.dart';

/// [result] が [Loaded] ならその値。そうでなければテストを失敗させる。
T loaded<T>(LoadResult<T> result) => switch (result) {
  Loaded(:final value) => value,
  _ => throw TestFailure('expected Loaded, got ${result.runtimeType}'),
};
