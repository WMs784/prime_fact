/// 設定や履歴の保存の失敗方針。
///
/// 保存先（`shared_preferences`）が使えなくても、この起動中の操作は止めない。画面の状態は
/// すでに更新してあるので、保存だけを諦めて続ける。呼び出し側は [bestEffort] で包む。
///
/// 読み込みの失敗は例外にせず、`LoadResult`（`load_result.dart`）で返す。破損
/// （`Corrupted`: 上書きしてよい）と保存先に触れない（`Unavailable`: 上書きしない）の扱いは、
/// 呼び出し側が `switch` で決める。
library;

/// [action]（保存など）を実行し、失敗しても例外を投げずに続ける。
Future<void> bestEffort(Future<void> Function() action) async {
  try {
    await action();
  } catch (_) {
    // 失敗しても、この起動中の状態は保つ
  }
}
