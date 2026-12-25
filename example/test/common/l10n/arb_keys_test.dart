import 'dart:convert';
import 'dart:io';

import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _read(String language) =>
    jsonDecode(File('lib/src/common/l10n/app_$language.arb').readAsStringSync())
        as Map<String, Object?>;

Set<String> _keys(Map<String, Object?> arb) => {
  for (final key in arb.keys)
    if (!key.startsWith('@')) key,
};

void main() {
  // The generator falls back to the template for a missing key: an English
  // screen would show one Russian text.
  test('every language has exactly the keys of the template', () {
    final template = _keys(_read('ru'));
    for (final locale in AppLocalizations.supportedLocales) {
      expect(_keys(_read(locale.languageCode)), template, reason: '$locale');
    }
  });

  test('no text is empty', () {
    for (final locale in AppLocalizations.supportedLocales) {
      final arb = _read(locale.languageCode);
      for (final key in _keys(arb)) {
        expect(arb[key], isNotEmpty, reason: '$locale $key');
      }
    }
  });
}
