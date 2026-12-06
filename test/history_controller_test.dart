import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:prime_fact/history/history_controller.dart';
import 'package:prime_fact/history/history_entry.dart';
import 'package:prime_fact/history/history_repository.dart';
import 'package:prime_fact/shared/load_result.dart';

import 'helpers/factorization.dart';

class _History implements HistoryRepository {
  new(this.onLoad);
  final Future<LoadResult<List<HistoryEntry>>> Function() onLoad;
  bool failSave = false;
  final saved = <List<String>>[];

  @override
  Future<LoadResult<List<HistoryEntry>>> load() => onLoad();

  @override
  Future<void> save(List<HistoryEntry> history) async {
    if (failSave) throw Exception('save');
    saved.add(history.map((e) => e.input).toList());
  }
}

final _t0 = DateTime(2026, 11, 21, 9, 30);

HistoryEntry _entry(String input) =>
    HistoryEntry.parse(input: input, timestamp: DateTime.utc(2026));

void main() {
  HistoryController make(_History repo) {
    final c = HistoryController(repository: repo, now: () => _t0);
    addTearDown(c.dispose);
    return c;
  }

  test('loads the saved history', () async {
    final c = make(_History(() async => Loaded([_entry('7')])));
    unawaited(c.load());
    await pumpEventQueue();
    expect(c.history.map((e) => e.input), ['7']);
  });

  test('an entry added before loading is kept after the saved ones', () async {
    final loading = Completer<LoadResult<List<HistoryEntry>>>();
    final repo = _History(() => loading.future);
    final c = make(repo);
    unawaited(c.load());

    final adding = c.add(fact('0'));
    await pumpEventQueue();
    // 読み込みが終わるまでは保存しない
    expect(repo.saved, isEmpty);
    expect(c.history.map((e) => e.input), ['0']);

    loading.complete(Loaded([_entry('7')]));
    await adding;
    expect(c.history.map((e) => e.input), ['7', '0']);
    expect(repo.saved.last, ['7', '0']);
  });

  test('is not saved when loading it failed', () async {
    final repo = _History(() async => const Unavailable());
    final c = make(repo);
    unawaited(c.load());
    await c.add(fact('0'));
    expect(c.history.map((e) => e.input), ['0']);
    expect(repo.saved, isEmpty);
  });

  test('a corrupted history is overwritten', () async {
    final repo = _History(() async => const Corrupted());
    final c = make(repo);
    unawaited(c.load());
    await c.add(fact('0'));
    expect(c.history.map((e) => e.input), ['0']);
    expect(repo.saved, [
      ['0'],
    ]);
  });

  test('a failed save keeps the entry', () async {
    final repo = _History(() async => const Loaded([]))..failSave = true;
    final c = make(repo);
    unawaited(c.load());
    await c.add(fact('0'));
    expect(c.history.map((e) => e.input), ['0']);
  });

  test('records the result with the time from now', () async {
    final repo = _History(() async => const Loaded([]));
    final c = make(repo);
    unawaited(c.load());
    await c.add(fact('12', '2^2x3'));
    await c.add(fact('7'));
    final [composite, prime] = c.history;
    expect(composite.input, '12');
    expect(composite.factors, '2^2x3');
    expect(composite.timestamp, _t0);
    // 素数は因数分解を保存しない
    expect(prime.input, '7');
    expect(prime.factors, isNull);
    expect(repo.saved.last, ['12', '7']);
  });

  test('cannot be changed from outside', () async {
    final c = make(_History(() async => const Loaded([])));
    unawaited(c.load());
    expect(() => c.history.add(_entry('1')), throwsUnsupportedError);
  });

  test('stays silent after dispose', () async {
    final loading = Completer<LoadResult<List<HistoryEntry>>>();
    final c = HistoryController(
      repository: _History(() => loading.future),
      now: () => _t0,
    );
    var notified = 0;
    c.addListener(() => notified++);
    final pending = c.load();
    c.dispose();
    loading.complete(Loaded([_entry('7')]));
    await pending;
    await c.add(fact('0'));
    expect(notified, 0);
  });
}
