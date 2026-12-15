@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// ARB の文言のキー（`@` で始まるメタデータと `@@locale` を除く）。
Set<String> _keysOf(String path) {
  final arb = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return arb.keys.where((k) => !k.startsWith('@')).toSet();
}

void main() {
  // 訳が足りなくても gen-l10n は警告だけで、英語の文言が出てしまう
  test('every language has the same message keys', () {
    final en = _keysOf('lib/l10n/app_en.arb');
    final ja = _keysOf('lib/l10n/app_ja.arb');
    expect(en, isNotEmpty);
    expect(en.difference(ja), isEmpty, reason: 'missing in app_ja.arb');
    expect(ja.difference(en), isEmpty, reason: 'missing in app_en.arb');
  });
}
