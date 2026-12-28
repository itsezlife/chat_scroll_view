/// How the user wants messages to look: the values until they choose, and
/// the ones a setting takes. What a stored setting does is
/// `stored_setting_test.dart`'s; the records are `app_stores_test.dart`'s.
library;

import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/message_settings.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeKeyValueStore storage;

  setUp(() => storage = FakeKeyValueStore());

  Future<StoredSetting<T>> load<T>(SettingDeclaration<T> declaration) async {
    final setting = await declaration.load(storage);
    addTearDown(setting.dispose);
    return setting;
  }

  test('large emoji are on, up to 3 on desktop, and corners are the '
      "message theme's 17, until the user chooses", () async {
    expect((await load(MessageSettings.largeEmoji)).value.value, isTrue);
    expect((await load(MessageSettings.largeEmojiDesktopLimit)).value.value, 3);
    expect((await load(MessageSettings.corners)).value.value, 17);
  });

  test('each choice is a record of its own', () async {
    await (await load(MessageSettings.largeEmojiDesktopLimit)).set(5);
    await (await load(MessageSettings.largeEmoji)).set(false);
    await (await load(MessageSettings.corners)).set(6);

    expect((await load(MessageSettings.largeEmojiDesktopLimit)).value.value, 5);
    expect((await load(MessageSettings.largeEmoji)).value.value, isFalse);
    expect((await load(MessageSettings.corners)).value.value, 6);
  });

  test('the desktop cap is from 1 to 20, each offered step among '
      'them', () async {
    final limit = await load(MessageSettings.largeEmojiDesktopLimit);

    expect(() => limit.set(0), throwsRangeError);
    expect(() => limit.set(21), throwsRangeError);
    for (final choice in MessageSettings.largeEmojiDesktopLimitChoices) {
      await limit.set(choice);
      expect(limit.value.value, choice);
    }
  });

  test('corners are from 0 to 17', () async {
    final corners = await load(MessageSettings.corners);

    expect(() => corners.set(-1), throwsRangeError);
    expect(() => corners.set(18), throwsRangeError);
    await corners.set(0);
    expect(corners.value.value, 0);
  });

  test('a record that is no choice leaves the default', () async {
    for (final (key, text) in const [
      ('large_emoji', 'maybe'),
      ('large_emoji_desktop_limit', '1000'),
      ('message_corners', '40'),
    ]) {
      await storage.write('chat_settings', key, StoredValue(text, version: 1));
    }

    expect((await load(MessageSettings.largeEmoji)).value.value, isTrue);
    expect((await load(MessageSettings.largeEmojiDesktopLimit)).value.value, 3);
    expect((await load(MessageSettings.corners)).value.value, 17);
  });
}
