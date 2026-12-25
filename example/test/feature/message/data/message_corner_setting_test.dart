/// The message corners the user keeps: loaded at start, changed from the
/// settings, kept across launches.
library;

import 'package:chat_scroll_view_example/src/feature/message/data/message_corner_setting.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeKeyValueStore storage;

  setUp(() => storage = FakeKeyValueStore());

  Future<MessageCornerSetting> load() async {
    final setting = await MessageCornerSetting.load(storage);
    addTearDown(setting.dispose);
    return setting;
  }

  test("is the message theme's radius until the user moves it", () async {
    final setting = await load();

    expect(setting.radius.value, MessageCornerSetting.defaultRadius);
  });

  test('a choice is seen at once, notified once and kept', () async {
    final setting = await load();
    var notified = 0;
    setting.radius.addListener(() => notified++);

    final saved = setting.set(6);

    expect(setting.radius.value, 6);
    expect(notified, 1);
    await saved;
    final reopened = await load();
    expect(reopened.radius.value, 6);
  });

  test('a choice is kept as a whole pixel', () async {
    final setting = await load();

    await setting.set(4.6);

    expect(setting.radius.value, 5);
  });

  test('choosing what is already chosen writes nothing', () async {
    final setting = await load();
    await setting.set(3);
    var notified = 0;
    setting.radius.addListener(() => notified++);

    await setting.set(3);

    expect(notified, 0);
  });

  test('a radius out of range is refused', () async {
    final setting = await load();

    expect(() => setting.set(18), throwsRangeError);
    expect(() => setting.set(-1), throwsRangeError);
  });

  test('a record of another version, out of range or not a number is the '
      'default', () async {
    for (final record in [
      const StoredValue('4', version: 2),
      const StoredValue('40', version: MessageCornerSetting.version),
      const StoredValue('round', version: MessageCornerSetting.version),
    ]) {
      await storage.write(
        MessageCornerSetting.namespace,
        MessageCornerSetting.key,
        record,
      );
      final setting = await load();
      expect(
        setting.radius.value,
        MessageCornerSetting.defaultRadius,
        reason: record.value,
      );
    }
  });
}
