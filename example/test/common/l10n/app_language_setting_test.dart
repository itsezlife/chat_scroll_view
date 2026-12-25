import 'dart:ui' show Locale;

import 'package:chat_scroll_view_example/src/common/l10n/app_language_setting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('without a choice the texts follow the device, and an unknown '
      'language reads English', (tester) async {
    final device = tester.platformDispatcher;
    addTearDown(device.clearLocalesTestValue);

    device.localesTestValue = const [Locale('ru', 'RU'), Locale('en')];
    expect(AppLanguage.system.localizations.localeName, 'ru');
    device.localesTestValue = const [Locale('ja')];
    expect(AppLanguage.system.localizations.localeName, 'en');
    expect(AppLanguage.russian.localizations.localeName, 'ru');
  });
}
