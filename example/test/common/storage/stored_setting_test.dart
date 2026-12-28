/// A one-value setting kept on the device: what it shows, when it writes,
/// and what a record it cannot read leaves.
library;

import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:content_model/content_model.dart' show StoredValue;
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

enum _Fruit { apple, pear }

const _count = SettingDeclaration<int>(
  namespace: 'test',
  key: 'count',
  codec: WholeNumberCodec(min: 1, max: 20),
  fallback: 3,
);

const _fruit = SettingDeclaration<_Fruit?>(
  namespace: 'test',
  key: 'fruit',
  codec: EnumNameCodec(_Fruit.values),
  fallback: null,
);

void main() {
  late FakeKeyValueStore storage;

  setUp(() => storage = FakeKeyValueStore());

  Future<StoredSetting<T>> load<T>(SettingDeclaration<T> declaration) async {
    final setting = await declaration.load(storage);
    addTearDown(setting.dispose);
    return setting;
  }

  test('is its fallback until chosen, and stores nothing for it', () async {
    final setting = await load(_count);

    expect(setting.value.value, 3);
    expect(storage.entries, isEmpty);
  });

  test('a choice is seen at once, notified once and kept', () async {
    final setting = await load(_count);
    var notified = 0;
    setting.value.addListener(() => notified++);

    final saved = setting.set(7);

    expect(setting.value.value, 7);
    expect(notified, 1);
    await saved;
    expect(storage.entries, {'test:count': const StoredValue('7', version: 1)});
    expect((await load(_count)).value.value, 7);
  });

  test('choosing what is chosen changes and writes nothing', () async {
    final setting = await load(_count);
    var notified = 0;
    setting.value.addListener(() => notified++);

    await setting.set(3);

    expect(notified, 0);
    expect(storage.writeCount, 0);
  });

  test('a value the codec refuses is neither shown nor written', () async {
    final setting = await load(_count);

    expect(() => setting.set(0), throwsRangeError);
    expect(() => setting.set(21), throwsRangeError);

    expect(setting.value.value, 3);
    expect(storage.writeCount, 0);
  });

  test('a record of another version, out of range or not a number is the '
      'fallback', () async {
    for (final record in const [
      StoredValue('7', version: 2),
      StoredValue('0', version: 1),
      StoredValue('1000', version: 1),
      StoredValue('many', version: 1),
    ]) {
      await storage.write('test', 'count', record);

      expect((await load(_count)).value.value, 3, reason: record.value);
    }
  });

  test('a storage that cannot be read is the fallback', () async {
    storage.failure = Exception('unreachable');

    expect((await load(_count)).value.value, 3);
  });

  test('null is no choice: it takes the record away', () async {
    final setting = await load(_fruit);
    expect(setting.value.value, isNull);

    await setting.set(_Fruit.pear);
    expect((await load(_fruit)).value.value, _Fruit.pear);

    await setting.set(null);
    expect(storage.entries, isEmpty);
    expect((await load(_fruit)).value.value, isNull);
  });

  test('a name of no value is the fallback', () async {
    await storage.write(
      'test',
      'fruit',
      const StoredValue('spoon', version: 1),
    );

    expect((await load(_fruit)).value.value, isNull);
  });

  test('a flag is one of its two words', () {
    const codec = FlagCodec(on: 'hidden', off: 'pinned');

    expect(codec.encode(true), 'hidden');
    expect(codec.encode(false), 'pinned');
    expect(codec.decode('hidden'), isTrue);
    expect(codec.decode('pinned'), isFalse);
    expect(() => codec.decode('maybe'), throwsFormatException);
  });
}
