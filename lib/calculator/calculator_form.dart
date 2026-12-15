import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prime_fact/calculator/calculator.dart';
import 'package:prime_fact/calculator/calculator_controller.dart';
import 'package:prime_fact/calculator/expression.dart';
import 'package:prime_fact/calculator/factorization.dart';
import 'package:prime_fact/calculator/operator_bar.dart';
import 'package:prime_fact/calculator/result_text.dart';
import 'package:prime_fact/calculator/spoken.dart';
import 'package:prime_fact/format/number_style.dart';
import 'package:prime_fact/l10n/app_localizations.dart';
import 'package:prime_fact/shared/share.dart';

class CalculatorForm extends StatefulWidget {
  const new({
    required this.calculator,
    required this.share,
    super.key,
    this.numberStyle = NumberStyle.plain,
    this.onCalculated,
  });

  /// 計算の実行。
  final Calculator calculator;

  /// 結果の共有の仕方。
  final ResultSharer share;

  /// 計算に成功したとき、その結果で呼ぶ（履歴に残すため）。
  final void Function(Factorization)? onCalculated;
  final NumberStyle numberStyle;

  @override
  State<CalculatorForm> createState() => _CalculatorFormState();
}

/// 入力できる文字数。式の途中の数や記号も含むので、数の上限（30 桁）より長くする。
const _maxInputLength = 100;

class _CalculatorFormState extends State<CalculatorForm> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  late final CalculatorController _calc;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _calc = CalculatorController(widget.calculator);
  }

  @override
  void dispose() {
    _calc.dispose();
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  /// 入力・エラー・結果をすべて消して初期状態に戻す。
  void _clear() {
    _text.clear();
    setState(() => _errorText = null);
    _calc.clearOutput();
  }

  /// 正規化した入力 [input] を計算して返す。不正な場合は _errorText を設定して null を返す。
  BigInt? _evaluate(AppLocalizations loc, String input) {
    final (value, error) = input.isEmpty
        ? (null, loc.errorEmpty)
        : switch (evaluateExpression(input)) {
            Evaluated(:final value) => (value, null),
            InvalidExpression() => (null, loc.errorInvalidExpression),
            TooLarge() => (null, loc.errorTooLarge),
          };
    setState(() => _errorText = error);
    return value;
  }

  void _clearError() {
    if (_errorText != null) setState(() => _errorText = null);
  }

  Future<void> _calculate() async {
    final loc = AppLocalizations.of(context)!;
    final input = normalizeExpression(_text.text);
    final inputNumber = _evaluate(loc, input);
    if (inputNumber == null) {
      _calc.clearOutput();
      return;
    }
    final result = await _calc.calculate(
      inputNumber,
      expression: isPlainNumber(input) ? null : input,
    );
    if (!mounted || result == null) return;
    widget.onCalculated?.call(result);
  }

  Future<void> _copy(AppLocalizations loc) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: _displayed(loc)));
    messenger.showSnackBar(SnackBar(content: Text(loc.copied)));
  }

  Future<void> _share(BuildContext buttonContext, AppLocalizations loc) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final outcome = await widget.share(
        _displayed(loc),
        originOf(buttonContext),
      );
      // 共有シートがない環境ではコピーになるので、そのことを知らせる
      if (outcome == ShareOutcome.copied) {
        messenger.showSnackBar(SnackBar(content: Text(loc.copied)));
      }
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(loc.shareFailed)));
    }
  }

  /// 表示・コピー・共有に使う、形式を適用した結果。[breakable] は画面に出すときだけ
  /// （折り返し用の不可視文字をコピー・共有に混ぜない）。
  String _displayed(AppLocalizations loc, {bool breakable = false}) =>
      switch (_calc.output) {
        null => '',
        FailedOutput() => loc.calcFailed,
        CalculatedOutput(
          :final factorization,
          :final trivia,
          :final expression,
        ) =>
          [
            if (expression != null)
              expressionLine(
                loc,
                expression,
                factorization.n,
                widget.numberStyle,
                breakable: breakable,
              ),
            ...resultLines(
              loc,
              factorization,
              trivia,
              widget.numberStyle,
              breakable: breakable,
            ),
          ].join('\n'),
      };

  /// 数だけを入力しているときの桁数。式では文字数と桁数が合わないので空にする
  /// （null にすると 1 行分の高さが消えて、下のボタンが動く）。
  Widget _digitCounter(
    BuildContext context, {
    required int currentLength,
    required int? maxLength,
    required bool isFocused,
  }) {
    final isNumber =
        currentLength == 0 || isPlainNumber(normalizeExpression(_text.text));
    return Text(isNumber ? '$currentLength/30' : '');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _calc,
    builder: (context, _) => _form(context),
  );

  Widget _form(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final output = _calc.output;
    final isLoading = _calc.isLoading;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TextField(
            controller: _text,
            focusNode: _focus,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.allow(expressionCharacters),
            ],
            style: const TextStyle(fontSize: 18),
            textAlign: TextAlign.center,
            maxLength: _maxInputLength,
            buildCounter: _digitCounter,
            decoration: InputDecoration(
              errorText: _errorText,
              hintText: AppLocalizations.of(context)!.description,
              hintTextDirection: TextDirection.ltr,
              hintStyle: TextStyle(
                fontSize: 18,
                color: Theme.of(context).hintColor,
              ),
            ),
            textInputAction: TextInputAction.done,
            onChanged: (_) => _clearError(),
            onSubmitted: isLoading ? null : (_) => _calculate(),
          ),
          ListenableBuilder(
            listenable: _focus,
            builder: (context, _) => OperatorBar(
              controller: _text,
              visible: _focus.hasFocus,
              maxLength: _maxInputLength,
              onInserted: _clearError,
            ),
          ),
          // クリアは消すものがないときも置いておく（隠すと判定ボタンの位置が動くため）
          // 狭い画面や大きい文字では折り返す
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _text,
                builder: (context, value, _) => OutlinedButton(
                  onPressed:
                      !isLoading &&
                          (value.text.isNotEmpty ||
                              output != null ||
                              _errorText != null)
                      ? _clear
                      : null,
                  child: Text(
                    loc.clearInput,
                    style: const TextStyle(fontSize: 20),
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: isLoading ? null : _calculate,
                child: Text(
                  AppLocalizations.of(context)!.button,
                  style: const TextStyle(fontSize: 20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // 読み込み中と結果表示で高さが変わると入力欄が動くので、最低の高さを確保する
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 120),
            child: isLoading
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(
                          semanticsLabel: loc.calculating,
                        ),
                        TextButton(
                          onPressed: () => _calc.cancel(),
                          child: Text(loc.cancelCalculation),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        // 長い因数分解は折り返して表示する。コピーはボタンから（選択コピーだと折り返し用の不可視文字が混ざるため）
                        // 結果が出たらスクリーンリーダーが読み上げる。読み上げ用の文は
                        // 記号（^ x）や折り返し用の不可視文字を含まない形にする
                        // （式の行は入力欄で読めるので、値から始まる結果だけを読む）
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _displayed(loc, breakable: true),
                            semanticsLabel: output is CalculatedOutput
                                ? spokenResult(
                                    loc,
                                    output.factorization,
                                    output.trivia,
                                    numberStyle: widget.numberStyle,
                                  )
                                : null,
                            key: const ValueKey('result'),
                            style: const TextStyle(fontSize: 20),
                          ),
                        ),
                      ),
                      if (output is CalculatedOutput)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                              tooltip: loc.copyResult,
                              icon: const Icon(Icons.copy),
                              onPressed: () => _copy(loc),
                            ),
                            Builder(
                              builder: (buttonContext) => IconButton(
                                tooltip: loc.shareResult,
                                icon: const Icon(Icons.share),
                                onPressed: () => _share(buttonContext, loc),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
