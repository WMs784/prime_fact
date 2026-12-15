import 'package:material_ui/material_ui.dart';

/// 数字キーボードで打てない演算子と括弧を、[controller] のカーソル位置に入れるボタンの列。
///
/// [visible] が false でも場所は空けておく（出入りで下のボタンの位置が動くと、押し間違えるため）。
class OperatorBar extends StatelessWidget {
  const new({
    required this.controller,
    required this.visible,
    required this.maxLength,
    required this.onInserted,
    super.key,
  });

  final TextEditingController controller;
  final bool visible;

  /// 入力欄の最大の文字数。超えるときは入れない。
  final int maxLength;

  /// 入れたあとに呼ぶ（コードからの変更では `TextField.onChanged` が呼ばれないため）。
  final VoidCallback onInserted;

  static const _symbols = ['+', '−', '×', '^', '(', ')'];

  void _insert(String symbol) {
    final value = controller.value;
    // まだカーソルがなければ末尾に入れる
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    final text = value.text.replaceRange(
      selection.start,
      selection.end,
      symbol,
    );
    if (text.length > maxLength) return;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: selection.start + symbol.length,
      ),
    );
    onInserted();
  }

  @override
  Widget build(BuildContext context) => Visibility.maintain(
    visible: visible,
    // ボタンを押しても入力欄からフォーカスを外さない（外れるとこの列とキーボードが消える）
    child: TextFieldTapRegion(
      child: ExcludeFocus(
        child: Row(
          children: [
            for (final symbol in _symbols)
              Expanded(
                child: TextButton(
                  onPressed: () => _insert(symbol),
                  child: Text(symbol, style: const TextStyle(fontSize: 20)),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
