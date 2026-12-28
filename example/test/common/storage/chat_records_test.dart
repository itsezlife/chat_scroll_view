/// One record per chat, by the chat's id: what a read sees of a write, and
/// what becomes of a record kept under the key an earlier version gave it.
library;

import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_records.dart';
import 'package:content_model/content_model.dart' show StoredValue;
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

const _one = StoredValue('one', version: 1);
const _two = StoredValue('two', version: 2);

void main() {
  late FakeKeyValueStore storage;

  setUp(() => storage = FakeKeyValueStore());

  ChatRecords open() => ChatRecords(storage, namespace: 'test');

  test('keeps a record per chat, seen before it lands and after a '
      'relaunch', () async {
    final records = open();
    final pending = records.write(const ChatId('ada'), _one);

    expect(await records.read(const ChatId('ada')), _one);
    expect(await records.read(const ChatId('grace')), isNull);
    await pending;
    expect(await open().read(const ChatId('ada')), _one);
    expect(storage.entries, {'test:ada': _one});
  });

  test('a null takes the record away', () async {
    final records = open();
    await records.write(const ChatId('ada'), _one);

    await records.write(const ChatId('ada'), null);

    expect(await records.read(const ChatId('ada')), isNull);
    expect(storage.entries, isEmpty);
  });

  test('a chat id outside the key-value name alphabet is refused', () async {
    await expectLater(open().read(const ChatId('a/b')), throwsArgumentError);
    await expectLater(
      open().write(const ChatId('a/b'), _one),
      throwsArgumentError,
    );
  });

  group('a record under its old key', () {
    test('is read once and moves to the id, version and all', () async {
      await storage.write('test', 'comments.ada', _two);
      await storage.write('test', 'comments', _one);

      expect(await open().read(const ChatId('ada')), _two);
      expect(await open().read(const ChatId('chat')), _one);
      await pumpEventQueue();

      expect(storage.entries, {'test:ada': _two, 'test:chat': _one});
      expect(await open().read(const ChatId('ada')), _two);
    });

    test('gives way to one under the id', () async {
      await storage.write('test', 'comments.ada', _one);
      await storage.write('test', 'ada', _two);

      expect(await open().read(const ChatId('ada')), _two);
    });

    test('does not come back once the chat was written, unread or '
        'not', () async {
      await storage.write('test', 'comments.ada', _one);

      await open().write(const ChatId('ada'), null);

      expect(await open().read(const ChatId('ada')), isNull);
      expect(storage.entries, isEmpty);
    });

    test('never lands over a write made while it was read', () async {
      await storage.write('test', 'comments.ada', _one);
      final records = open();

      final reading = records.read(const ChatId('ada'));
      await records.write(const ChatId('ada'), _two);

      expect(await reading, _two);
      await pumpEventQueue();
      expect(storage.entries, {'test:ada': _two});
    });
  });
}
