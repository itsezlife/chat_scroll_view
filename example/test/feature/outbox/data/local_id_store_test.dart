import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a chat keeps its local ids by server id across a new store', () async {
    final storage = FakeKeyValueStore();
    await LocalIdStore(storage).write(const ChatId('c 1'), {20: 21, 21: 22});

    expect(await LocalIdStore(storage).read(const ChatId('c 1')), {
      20: 21,
      21: 22,
    });
    expect(await LocalIdStore(storage).read(const ChatId('other')), isEmpty);
  });

  test('a value of another version, or one that does not decode, reads as '
      'none', () async {
    final storage = FakeKeyValueStore();
    await storage.write(
      LocalIdStore.namespace,
      '6331',
      const StoredValue('{"ids": []}', version: 99),
    );
    await storage.write(
      LocalIdStore.namespace,
      '6332',
      const StoredValue('nope', version: LocalIdStore.version),
    );

    expect(await LocalIdStore(storage).read(const ChatId('c1')), isEmpty);
    expect(await LocalIdStore(storage).read(const ChatId('c2')), isEmpty);
  });

  test('ids kept on devices decode, and are written the same', () {
    const kept = '{"ids":[{"server":3,"local":4},{"server":20,"local":21}]}';
    const codec = LocalIdsCodec();

    expect(codec.decode(kept), {3: 4, 20: 21});
    expect(codec.encode({20: 21, 3: 4}), kept);
  });

  test('the codec names what it cannot read', () {
    const codec = LocalIdsCodec();
    Matcher naming(String field) => throwsA(
      isA<FormatException>().having(
        (e) => e.message,
        'message',
        contains(field),
      ),
    );

    expect(codec.decode(codec.encode({3: 5, 1: 2})), {1: 2, 3: 5});
    expect(() => codec.decode('{}'), naming('ids'));
    expect(() => codec.decode('{"ids": [{"server": 1}]}'), naming('local'));
    expect(
      () => codec.decode(
        '{"ids": [{"server": 1, "local": 2}, {"server": 1, "local": 3}]}',
      ),
      naming('twice'),
    );
  });
}
