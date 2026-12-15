import 'package:flutter_test/flutter_test.dart';
import 'package:prime_fact/calculator/expression.dart';

void main() {
  ExpressionResult run(String text) =>
      evaluateExpression(normalizeExpression(text));

  final nines = '9' * 30;

  group('evaluates', () {
    for (final (text, expected) in [
      ('360', '360'),
      ('007', '7'),
      ('2*3+4^4', '262'),
      ('2+3*4', '14'),
      ('2*3^2', '18'),
      ('(1+2)*3', '9'),
      ('((2))', '2'),
      // ^ は右結合、- は左結合
      ('2^3^2', '512'),
      ('10-3-2', '5'),
      // 符号は ^ より弱く * より強い
      ('-2^2', '-4'),
      ('(-2)^2', '4'),
      ('(-2)^3', '-8'),
      ('2*-3', '-6'),
      ('3-5', '-2'),
      ('2^0', '1'),
      ('2^1', '2'),
      // 10^15 を超えても誤差が出ない
      ('123456789012345678901234567890+1', '123456789012345678901234567891'),
      ('2^99', '633825300114114700748351602688'),
      ('2^61-1', '2305843009213693951'),
    ]) {
      test('$text = $expected', () {
        final result = run(text);
        expect(result, isA<Evaluated>());
        expect((result as Evaluated).value, BigInt.parse(expected));
      });
    }

    test('0 and ±1 to a huge power, without computing it', () {
      for (final (text, expected) in [
        ('0^0', 1),
        ('0^$nines', 0),
        ('1^$nines', 1),
        ('(-1)^0', 1),
        ('(-1)^$nines', -1),
        ('(-1)^($nines-1)', 1),
      ]) {
        expect((run(text) as Evaluated).value, BigInt.from(expected));
      }
    });
  });

  group('rejects', () {
    for (final text in [
      '',
      '2*',
      '+2',
      '(1+2',
      '1+2)',
      '()',
      '2(3)',
      '2**3',
      '12/4',
      '12÷4',
      '2^-1',
      '2^(-1)',
      // 大きすぎる部分があっても、構文の誤りを先に知らせる
      '9^9^9+',
    ]) {
      test('"$text" as invalid', () {
        expect(run(text), isA<InvalidExpression>());
      });
    }

    for (final text in [
      '1$nines',
      '$nines+1',
      '-$nines-1',
      '$nines*2',
      '10^30',
      '2^100',
      '2^101',
      '9^9^9',
      // 途中の値にも上限がある
      '10^30-10^30',
    ]) {
      test('$text as too large', () {
        expect(run(text), isA<TooLarge>());
      });
    }

    test('but accepts exactly 30 digits', () {
      expect((run(nines) as Evaluated).value, BigInt.parse(nines));
      expect((run('-$nines') as Evaluated).value, -BigInt.parse(nines));
    });
  });

  test('full-width characters and other symbols are normalized', () {
    expect(normalizeExpression('（１＋２）×３－４＾５'), '(1+2)*3-4^5');
    expect(normalizeExpression('2x3X4ｘ5Ｘ6＊7'), '2*3*4*5*6*7');
    expect(normalizeExpression('9−1ー2'), '9-1-2');
    expect(normalizeExpression('8÷2／1'), '8/2/1');
  });

  test('every accepted character is normalized to a known one', () {
    const accepted = '0123456789０１２３４５６７８９+＋-－−ー*＊×xXｘＸ^＾()（）/／÷';
    for (final c in accepted.split('')) {
      expect(expressionCharacters.hasMatch(c), isTrue, reason: c);
      expect('0123456789+-*^()/', contains(normalizeExpression(c)));
    }
    for (final c in ['a', ',', ' ', '.', '万', '=']) {
      expect(expressionCharacters.hasMatch(c), isFalse, reason: c);
    }
  });

  test('isPlainNumber is true only for digits', () {
    expect(isPlainNumber('123'), isTrue);
    expect(isPlainNumber(''), isFalse);
    expect(isPlainNumber('1+2'), isFalse);
    expect(isPlainNumber('-1'), isFalse);
  });
}
