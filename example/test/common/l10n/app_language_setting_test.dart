import 'dart:ui' show Locale;

import 'package:chat_scroll_view_example/src/common/l10n/app_language_setting.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a choice is kept across launches', () async {
    final store = FakeKeyValueStore();
    final setting = await AppLanguageSetting.load(store);
    addTearDown(setting.dispose);
    expect(setting.language.value, AppLanguage.system);

    await setting.set(AppLanguage.russian);
    expect(setting.localizations.localeName, 'ru');

    final again = await AppLanguageSetting.load(store);
    addTearDown(again.dispose);
    expect(again.language.value, AppLanguage.russian);
  });

  test('a record of another version or of no language is ignored', () async {
    for (final record in const [
      StoredValue('klingon', version: AppLanguageSetting.version),
      StoredValue('russian', version: AppLanguageSetting.version + 1),
    ]) {
      final store = FakeKeyValueStore();
      await store.write(
        AppLanguageSetting.namespace,
        AppLanguageSetting.key,
        record,
      );
      final setting = await AppLanguageSetting.load(store);
      addTearDown(setting.dispose);
      expect(setting.language.value, AppLanguage.system);
    }
  });

  testWidgets('without a choice the texts follow the device, and an unknown '
      'language reads English', (tester) async {
    final setting = await AppLanguageSetting.load(FakeKeyValueStore());
    addTearDown(setting.dispose);
    final device = tester.platformDispatcher;
    addTearDown(device.clearLocalesTestValue);

    device.localesTestValue = const [Locale('ru', 'RU'), Locale('en')];
    expect(setting.localizations.localeName, 'ru');
    device.localesTestValue = const [Locale('ja')];
    expect(setting.localizations.localeName, 'en');
    await setting.set(AppLanguage.russian);
    expect(setting.localizations.localeName, 'ru');
  });
}
