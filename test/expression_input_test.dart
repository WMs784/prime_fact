import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prime_fact/app/app_dependencies.dart';
import 'package:prime_fact/calculator/judge.dart';
import 'package:prime_fact/calculator/operator_bar.dart';
import 'package:prime_fact/main.dart';
import 'package:prime_fact/shared/share.dart' show ShareOutcome;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<BigInt> calculated;
  late List<String> shared;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calculated = [];
    shared = [];
  });

  Future<void> pump(WidgetTester tester, [String language = 'en']) async {
    tester.platformDispatcher.localesTestValue = [Locale(language)];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      PrimeFactApp(
        dependencies: AppDependencies(
          calculator: (n, _) async {
            calculated.add(n);
            return factorizeSync(n);
          },
          share: (text, _) async {
            shared.add(text);
            return ShareOutcome.sheet;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final field = find.byType(TextField);
  TextEditingController input(WidgetTester tester) =>
      tester.widget<TextField>(field).controller!;
  String result(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const ValueKey('result'))).data!;
  Finder operatorButton(String symbol) =>
      find.widgetWithText(TextButton, symbol);
  bool barVisible(WidgetTester tester) =>
      tester.widget<OperatorBar>(find.byType(OperatorBar)).visible;

  Future<void> calculate(WidgetTester tester, String text) async {
    await tester.enterText(field, text);
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
  }

  testWidgets('an expression is evaluated and then factorized', (tester) async {
    await pump(tester);
    await calculate(tester, '2*3+4^4');

    expect(calculated, [BigInt.from(262)]);
    expect(result(tester).replaceAll('​', '').split('\n'), [
      '2×3+4^4 = 262',
      '262 is not a prime number',
      '262=2x131',
    ]);

    await tester.tap(find.byIcon(Icons.share));
    await tester.pumpAndSettle();
    expect(shared.single, startsWith('2×3+4^4 = 262\n262 is not'));
  });

  testWidgets('a plain number shows no expression line', (tester) async {
    await pump(tester);
    await calculate(tester, '360');
    expect(result(tester), startsWith('360 is not a prime number'));
  });

  for (final (language, text, error) in [
    ('ja', '2*', '式が正しくありません'),
    ('ja', '9^9^9', '30桁を超える数は計算できません'),
    ('en', '12/4', 'Invalid expression'),
    ('en', '1' * 31, 'Numbers over 30 digits are not supported'),
  ]) {
    testWidgets('"$text" shows an error ($language)', (tester) async {
      await pump(tester, language);
      await calculate(tester, text);
      expect(find.text(error), findsOneWidget);
      expect(calculated, isEmpty);
    });
  }

  testWidgets('the digit count is shown only for a plain number', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('0/30'), findsOneWidget);
    final button = find.byType(ElevatedButton);
    await tester.enterText(field, '123');
    await tester.pump();
    expect(find.text('3/30'), findsOneWidget);
    final before = tester.getTopLeft(button);
    await tester.enterText(field, '123+4');
    await tester.pump();
    expect(find.textContaining('/30'), findsNothing);
    expect(tester.getTopLeft(button), before);
  });

  testWidgets('the operator buttons appear with focus without moving others', (
    tester,
  ) async {
    await pump(tester);
    final button = find.byType(ElevatedButton);
    final before = tester.getTopLeft(button);
    expect(barVisible(tester), isFalse);

    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(barVisible(tester), isTrue);
    expect(tester.getTopLeft(button), before);
  });

  testWidgets('operator buttons insert at the cursor and replace a selection', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(field, '23');
    input(tester).selection = const TextSelection.collapsed(offset: 1);
    await tester.pump();
    // マウスでは入力欄の外を押すとフォーカスが外れるが、このボタンでは外れない
    await tester.tap(operatorButton('×'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(input(tester).text, '2×3');
    expect(input(tester).selection, const TextSelection.collapsed(offset: 2));
    expect(barVisible(tester), isTrue);

    input(tester).selection = const TextSelection(
      baseOffset: 1,
      extentOffset: 2,
    );
    await tester.tap(operatorButton('^'));
    await tester.pumpAndSettle();
    expect(input(tester).text, '2^3');

    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(calculated, [BigInt.from(8)]);
  });

  testWidgets('an operator button clears the error and respects the limit', (
    tester,
  ) async {
    await pump(tester);
    await calculate(tester, '2*');
    expect(find.text('Invalid expression'), findsOneWidget);
    await tester.tap(operatorButton('('));
    await tester.pumpAndSettle();
    expect(find.text('Invalid expression'), findsNothing);

    await tester.enterText(field, '1' * 100);
    await tester.tap(operatorButton('+'));
    await tester.pumpAndSettle();
    expect(input(tester).text, '1' * 100);
  });

  testWidgets('without a cursor the symbol goes to the end', (tester) async {
    final controller = TextEditingController.fromValue(
      const TextEditingValue(text: '12'),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: OperatorBar(
            controller: controller,
            visible: true,
            maxLength: 10,
            onInserted: () {},
          ),
        ),
      ),
    );
    await tester.tap(operatorButton('−'));
    expect(controller.text, '12−');
  });
}
