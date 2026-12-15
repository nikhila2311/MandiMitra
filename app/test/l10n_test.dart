import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Set<String> keys(String path) => (jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>)
    .keys
    .where((k) => !k.startsWith('@'))
    .toSet();

void main() {
  test('every en key has a te translation and vice versa', () {
    final en = keys('lib/l10n/app_en.arb');
    final te = keys('lib/l10n/app_te.arb');
    expect(en.difference(te), isEmpty, reason: 'missing in te');
    expect(te.difference(en), isEmpty, reason: 'missing in en');
    expect(en.length, greaterThan(40));
  });

  test('no empty translations', () {
    for (final f in ['lib/l10n/app_en.arb', 'lib/l10n/app_te.arb']) {
      final m = jsonDecode(File(f).readAsStringSync()) as Map<String, dynamic>;
      m.forEach((k, v) {
        if (!k.startsWith('@')) expect((v as String).trim(), isNotEmpty, reason: '$f:$k');
      });
    }
  });
}
