import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:prime_fact/history/history_entry.dart';
import 'package:prime_fact/history/history_repository.dart';
import 'package:prime_fact/shared/load_result.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/factorization.dart';
import 'helpers/load_result.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('HistoryEntry', () {
    test('toJson / fromJson round trip', () {
      final e = HistoryEntry.parse(
        input: '12',
        factors: '2^2x3',
        timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5),
      );
      final back = HistoryEntry.fromJson(
        jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>,
      );
      expect(back.input, e.input);
      expect(back.factors, '2^2x3');
      expect(back.timestamp, e.timestamp);
    });

    test('fromJson accepts a numeric input (legacy data)', () {
      final e = HistoryEntry.fromJson({
        'input': 12,
        'result': 'r',
        'timestamp': '2026-01-02T03:04:05.000Z',
      });
      expect(e.input, '12');
    });

    test('fromJson migrates legacy result strings to factors', () {
      for (final result in [
        '12 is not prime\n12=2^2x3',
        '12は素数ではありません\n12=2^2x3',
      ]) {
        final e = HistoryEntry.fromJson({
          'input': '12',
          'result': result,
          'timestamp': '2026-01-02T03:04:05.000Z',
        });
        expect(e.factors, '2^2x3');
      }
      final prime = HistoryEntry.fromJson({
        'input': '7',
        'result': '7 is a prime number!',
        'timestamp': '2026-01-02T03:04:05.000Z',
      });
      expect(prime.factors, isNull);
    });

    test('factors are stored only for a composite', () {
      final t = DateTime.utc(2026);
      final composite = HistoryEntry(fact('12', '2^2x3'), timestamp: t);
      expect(composite.input, '12');
      expect(composite.factors, '2^2x3');
      expect(composite.timestamp, t);
      for (final n in ['7', '1']) {
        final e = HistoryEntry(fact(n), timestamp: t);
        expect(e.input, n);
        expect(e.factors, isNull, reason: n);
      }
    });

    test('factorization is restored from the stored data', () {
      final composite = HistoryEntry.parse(
        input: '12',
        factors: '2^2x3',
        timestamp: DateTime.utc(2026),
      ).factorization;
      expect(composite.n, BigInt.from(12));
      expect(composite.notation, '2^2x3');
      expect(composite.isComposite, isTrue);

      final prime = HistoryEntry.parse(
        input: '7',
        timestamp: DateTime.utc(2026),
      );
      expect(prime.factorization.isPrime, isTrue);
    });
  });

  group('PrefsHistoryRepository', () {
    PrefsHistoryRepository repo() =>
        PrefsHistoryRepository(SharedPreferences.getInstance);

    test('load returns empty list when nothing is stored', () async {
      expect(loaded(await repo().load()), isEmpty);
    });

    test('save then load preserves order and content', () async {
      final r = repo();
      final entries = [
        HistoryEntry.parse(input: '7', timestamp: DateTime.utc(2026)),
        HistoryEntry.parse(
          input: '8',
          factors: '2^3',
          timestamp: DateTime.utc(2026, 1, 2),
        ),
      ];
      await r.save(entries);
      final history = loaded(await r.load());
      expect(history.map((e) => e.input), ['7', '8']);
      expect(history.map((e) => e.factors), [null, '2^3']);
      expect(history.last.timestamp, DateTime.utc(2026, 1, 2));
    });

    test('data that is not JSON is corrupted', () async {
      SharedPreferences.setMockInitialValues({
        'calculation_history': 'not json',
      });
      expect(await repo().load(), isA<Corrupted<List<HistoryEntry>>>());
    });

    test('unreadable factors are corrupted', () async {
      SharedPreferences.setMockInitialValues({
        'calculation_history': jsonEncode([
          {
            'input': '12',
            'factors': '2^2*3',
            'timestamp': '2026-01-02T03:04:05.000Z',
          },
        ]),
      });
      expect(await repo().load(), isA<Corrupted<List<HistoryEntry>>>());
    });

    test('an unavailable storage is reported, not thrown', () async {
      final r = PrefsHistoryRepository(
        () async => throw Exception('no storage'),
      );
      expect(await r.load(), isA<Unavailable<List<HistoryEntry>>>());
    });
  });
}
