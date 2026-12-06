/// 保存先からの読み込みの結果。Repository の `load*` は例外を投げず、これを返す。
///
/// 失敗の種類ごとに扱いが違う（壊れたデータは上書きしてよいが、保存先に触れないときに
/// 上書きすると、残っているかもしれないデータを消す）。呼び出し側は `switch` で全部の場合を
/// 書くので、扱いを漏らすとコンパイルエラーになる。
sealed class LoadResult<T> {
  const new();
}

/// 読めた。何も保存されていないときの値（空の履歴・未開始・既定値）も含む。
final class Loaded<T> extends LoadResult<T> {
  const new(this.value);
  final T value;
}

/// 保存データが壊れていて読めなかった。保存先は使えるので、上書きしてよい。
final class Corrupted<T> extends LoadResult<T> {
  const new();
}

/// 保存先自体にアクセスできなかった。保存済みのデータが残っているかもしれないので、
/// 上書きしない。
final class Unavailable<T> extends LoadResult<T> {
  const new(this.error);

  /// 原因（調査用）。
  final Object error;
}
