/// What the fake account's update log keeps between runs, as text.
///
/// **Seam:** [SyncSourceStateCodec], and `SyncSource$Fake.load` over a store
/// that holds a value.
library;

import 'package:chat_scroll_view_example/src/backend/fake/account_session.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source_state.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

// As version 1 is on devices.
const _kept =
    '{"pts":11,"read":{"ada":10},"pinned":["ada","grace"],"muted":["ada"],'
    '"markedUnread":["grace"],"archived":["alan"],"left":["alan"],'
    '"cleared":{"kurt":-1},"filters":[{"id":2,"title":"Personal","kinds":19,'
    '"excludeMuted":false,"excludeRead":false,"excludeArchived":true,'
    '"always":[],"never":[],"pinned":[]},{"id":4,"title":"Работа",'
    '"kinds":31,"excludeMuted":false,"excludeRead":false,'
    '"excludeArchived":false,"always":[],"never":["alan"],'
    '"pinned":["ada"]}],"contacts":["ada"],"seeded":true,'
    '"notify":{"direct":{"muted_until":null,"preview":true},'
    '"group":{"muted_until":4102444800,"preview":false},'
    '"channel":{"muted_until":null,"preview":true}}}';

void main() {
  const codec = SyncSourceStateCodec();

  test('a value kept on devices decodes, and is written the same', () {
    final state = codec.decode(_kept);

    expect(state.pts, 11);
    expect(state.readMarks, {const ChatId('ada'): 10});
    expect(state.pinned, const [ChatId('ada'), ChatId('grace')]);
    expect(state.muted, const {ChatId('ada')});
    expect(state.markedUnread, const {ChatId('grace')});
    expect(state.archived, const {ChatId('alan')});
    expect(state.left, const {ChatId('alan')});
    expect(state.cleared, {const ChatId('kurt'): -1});
    expect(state.contacts, const {ChatId('ada')});
    expect(state.seeded, isTrue);
    expect(state.notifySettings.group.preview, isFalse);
    expect(state.notifySettings.group.mute.until, DateTime.utc(2100));
    final filters = state.filters!.all.toList();
    expect(
      [for (final filter in filters) filter.title],
      ['Personal', 'Работа'],
    );
    expect(filters.last.never, const [ChatId('alan')]);
    expect(codec.encode(state), _kept);
  });

  test('a value of the first builds tells what was not kept yet', () {
    final state = codec.decode('{"pts":3,"read":{"ada":10,"grace":"x"}}');

    expect(state.pts, 3);
    expect(state.readMarks, {const ChatId('ada'): 10});
    expect(state.pinned, isEmpty);
    expect(state.filters, isNull);
    expect(state.contacts, isNull);
    expect(state.seeded, isFalse);
    expect(state.notifySettings, AccountNotifySettings.standard);
  });

  test('notification settings and a filter that do not decode are left '
      'out, the rest stays', () {
    final state = codec.decode(
      '{"pts":3,"read":{},"notify":{"direct":7},"filters":[{"id":"x"}]}',
    );

    expect(state.pts, 3);
    expect(state.notifySettings, AccountNotifySettings.standard);
    expect(state.filters!.all, isEmpty);
  });

  for (final value in ['not json', '[]', '{"pts":"x","read":{}}']) {
    test('a log over $value starts over', () async {
      expect(() => codec.decode(value), throwsFormatException);
      final store = FakeKeyValueStore();
      await store.write(
        SyncSource$Fake.namespace,
        'state',
        StoredValue(value, version: SyncSourceStateCodec.version),
      );
      final server = ChatServer$Fake();
      final log = await SyncSource$Fake.load(
        server: server,
        chats: const [],
        self: AccountSession$Fake.me,
        describe: (key) => null,
        store: store,
        latency: Duration.zero,
      );
      addTearDown(() {
        log.dispose();
        server.dispose();
      });

      expect(log.chatFilters, SyncSource$Fake.seedFilters);
      expect(log.pinned, isEmpty);
    });
  }
}
