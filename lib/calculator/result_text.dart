import 'package:prime_fact/calculator/factorization.dart';
import 'package:prime_fact/calculator/trivia.dart';
import 'package:prime_fact/format/number_style.dart';
import 'package:prime_fact/l10n/app_localizations.dart';
import 'package:prime_fact/shared/language.dart';

/// 折り返してよい位置に入れる、幅のない空白。
const _breakable = '\u200B';

/// 数の直後に続く見出し（「は素数です！」など）。[trivia] があればそちらを出す。
String resultHeader(AppLocalizations loc, Factorization f, Trivia? trivia) {
  if (trivia != null) return _triviaHeader(loc, trivia);
  return f.isPrime ? loc.isPrime : loc.isNotPrime;
}

/// [trivia] の見出し。素数/合成数の見出しの代わりに出す。
String _triviaHeader(AppLocalizations loc, Trivia trivia) => switch (trivia) {
  Trivia.ramanujan => loc.isRamanujanNumber,
  Trivia.grothendieck => loc.isGrothendieckPrime,
  Trivia.perfect => loc.isPerfectNumber,
  Trivia.mersenne => loc.isMersennePrime,
  Trivia.fermat => loc.isFermatPrime,
  Trivia.palindromicPrime => loc.isPalindromicPrime,
  Trivia.sophieGermainPrime => loc.isSophieGermainPrime,
  Trivia.twinPrime => loc.isTwinPrime,
};

/// [v] を [style] で整形する。負の数は符号を先頭に付ける。
String _number(AppLocalizations loc, BigInt v, NumberStyle style) {
  final digits = formatDigits('${v.abs()}', style, ja: isJapanese(loc));
  return v.isNegative ? '-$digits' : digits;
}

/// 式を入力したとき、結果の前に出す行（例: `2×3+4^4 = 262`）。
///
/// 式 [expression] は入力のまま出し、値 [value] だけを [style] で整形する。[breakable] なら
/// 演算子の直前でも折り返せるようにする（数字の途中では折り返さない）。
String expressionLine(
  AppLocalizations loc,
  String expression,
  BigInt value,
  NumberStyle style, {
  bool breakable = false,
}) {
  final shown = expression.replaceAll('*', '×');
  final left = breakable
      ? shown.replaceAllMapped(RegExp('[+×-]'), (m) => '$_breakable${m[0]}')
      : shown;
  return '$left = ${_number(loc, value, style)}';
}

/// 結果欄・コピー・共有・履歴に出す行。1 行目は見出し、合成数なら 2 行目に因数分解
/// （例: `60は素数ではありません` / `60=2^2x3x5`）。
///
/// 数（n と素因数）は [style] で整形し、指数は整形しない。[breakable] なら、因数分解の行の
/// 「=」の直後と「x」の直前だけで折り返せるよう幅のない空白を入れる（数字や「^」の途中では
/// 折り返さない）。コピー・共有の文には入れない。
///
/// 「=」でも折り返すのは、`n=` と最初の因数が続けて 1 行に収まらないため。これで `n=`
/// （30 桁なら 31 文字）が 1 行に入る幅（20sp で約 350dp）なら、数字の途中で折り返さない。
List<String> resultLines(
  AppLocalizations loc,
  Factorization f,
  Trivia? trivia,
  NumberStyle style, {
  bool breakable = false,
}) {
  String number(BigInt v) => _number(loc, v, style);

  final n = number(f.n);
  final header = '$n${resultHeader(loc, f, trivia)}';
  if (!f.isComposite) return [header];
  final b = breakable ? _breakable : '';
  final factors = f.factors
      .map(
        (p) => p.exponent == 1
            ? number(p.prime)
            : '${number(p.prime)}^${p.exponent}',
      )
      .join('${b}x');
  return [header, '$n=$b$factors'];
}
