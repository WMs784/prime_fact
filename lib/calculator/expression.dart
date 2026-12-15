import 'package:petitparser/petitparser.dart';

/// 式に入力できる文字。日本語入力の変換中に文字を書き換えないよう、全角や「×」も
/// そのまま受け付けて、計算するとき（[normalizeExpression]）に半角へ直す。
///
/// 割り算には対応しないが「/」「÷」も受け付ける。入力時に消すと、貼り付けた `12/4` が
/// 黙って `124` になるため（計算すると [InvalidExpression] になる）。
final RegExp expressionCharacters = RegExp(r'[0-9０-９+＋\-－−ー*＊×xXｘＸ^＾()（）/／÷]');

/// 扱える数の上限（30 桁）。計算の途中の値にも当てはめる。
final BigInt _limit = BigInt.from(10).pow(30);

/// 底の絶対値が 2 以上なら、指数がこれを超えると必ず [_limit] を超える（2^100 は 31 桁）。
final BigInt _maxExponent = BigInt.from(100);

/// 式の計算の結果。
sealed class ExpressionResult {
  const new();
}

/// 計算できた。
class Evaluated extends ExpressionResult {
  const new(this.value);

  final BigInt value;
}

/// 式として読めない。負の指数もこれにする（整数にならないため）。
class InvalidExpression extends ExpressionResult {
  const new();
}

/// 途中か最後の値が 30 桁を超える。
class TooLarge extends ExpressionResult {
  const new();
}

/// 計算を途中でやめて [result] を結果にする。
class _Stop implements Exception {
  const new(this.result);

  final ExpressionResult result;
}

/// 全角を半角に、掛け算の記号を `*` に、マイナスの記号を `-` にそろえる。
String normalizeExpression(String text) => text
    .replaceAllMapped(
      RegExp('[！-～]'),
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xFEE0),
    )
    .replaceAll(RegExp('[×xX]'), '*')
    .replaceAll(RegExp('[−ー]'), '-')
    .replaceAll('÷', '/');

/// 正規化した式 [normalized] が数字だけか（計算がなく、結果欄に式を出さなくてよい）。
bool isPlainNumber(String normalized) =>
    RegExp(r'^[0-9]+$').hasMatch(normalized);

/// 正規化した式 [normalized]（`+ - * ^ ( )`）を計算する。
///
/// 優先順位は強い順に `^`（右結合）、符号、`*`、`+` `-`。`-2^2` は -4 になる。
ExpressionResult evaluateExpression(String normalized) {
  // 先に最後まで構文を調べ、正しい式だけを計算する
  final parsed = _parser.parse(normalized);
  if (parsed is! Success<_Node>) return const InvalidExpression();
  try {
    return Evaluated(parsed.value());
  } on _Stop catch (stop) {
    return stop.result;
  }
}

/// 呼ぶとその部分の値を計算する。
typedef _Node = BigInt Function();

final Parser<_Node> _parser = _buildParser();

Parser<_Node> _buildParser() {
  final builder = ExpressionBuilder<_Node>()
    ..primitive(
      digit().plus().flatten().map(
        (digits) =>
            () => _checked(BigInt.parse(digits)),
      ),
    );
  builder.group().wrapper(char('('), char(')'), (_, value, _) => value);
  builder.group().right(
    char('^'),
    (l, _, r) =>
        () => _pow(l(), r()),
  );
  builder.group().prefix(
    char('-'),
    (_, value) =>
        () => -value(),
  );
  builder.group().left(
    char('*'),
    (l, _, r) =>
        () => _checked(l() * r()),
  );
  builder.group()
    ..left(
      char('+'),
      (l, _, r) =>
          () => _checked(l() + r()),
    )
    ..left(
      char('-'),
      (l, _, r) =>
          () => _checked(l() - r()),
    );
  return builder.build().end();
}

BigInt _checked(BigInt value) {
  if (value.abs() >= _limit) throw const _Stop(TooLarge());
  return value;
}

/// [base] の [exponent] 乗。`9^9^9` のような巨大な値は、計算する前に止める。
BigInt _pow(BigInt base, BigInt exponent) {
  if (exponent.isNegative) throw const _Stop(InvalidExpression());
  // 0 と ±1 は指数がいくら大きくても桁が増えない
  if (base.abs() <= BigInt.one) {
    if (exponent == BigInt.zero) return BigInt.one;
    return exponent.isEven ? base.abs() : base;
  }
  if (exponent > _maxExponent) throw const _Stop(TooLarge());
  return _checked(base.pow(exponent.toInt()));
}
