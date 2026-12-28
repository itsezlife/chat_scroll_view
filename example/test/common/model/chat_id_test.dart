/// A chat's id is kept as the same text everywhere it was always kept: a
/// store's key, a notification's payload, the server's state. A changed
/// text would lose the reader's drafts and places at an update.
library;

import 'package:chat_outbox/chat_outbox.dart' as outbox show ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatCenterBand;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_center_band_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store_stored.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/platform/notice_answers_vm.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show FakeKeyValueStore;
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_account.dart';

void main() {
  const ada = ChatId('ada');
  const remote = ChatId('backend.3');
  const old = ChatId('chat');

  group('the stores keep a chat under its own text', () {
    late FakeKeyValueStore storage;

    setUp(() => storage = FakeKeyValueStore());

    Iterable<String> keys() => storage.entries.keys;

    test('the reading place', () async {
      final store = ChatCenterBandStore(storage);
      const band = ChatCenterBand(messageId: 7, offsetFromMessageTop: 3);
      await store.write(ada, band);
      await store.write(remote, band);

      expect(keys(), {'chat_center_band:ada', 'chat_center_band:backend.3'});
      expect(await ChatCenterBandStore(storage).read(remote), band);
    });

    test('the draft, the one of an earlier version too', () async {
      await storage.write(
        'chat_draft',
        'comments',
        const StoredValue('{"body":"old"}', version: 2),
      );
      await storage.write(
        'chat_draft',
        'comments.ada',
        const StoredValue('{"body":"older"}', version: 2),
      );
      final store = DraftStore$Stored(storage);

      expect((await store.read(old))?.markdown, 'old');
      expect((await store.read(ada))?.markdown, 'older');
      await store.write(remote, const ComposerDraft(markdown: 'new'));
      await pumpEventQueue();

      expect(keys(), {
        'chat_draft:chat',
        'chat_draft:ada',
        'chat_draft:backend.3',
      });
    });

    test('the local ids', () async {
      await LocalIdStore(storage).write(ada, {1: 2});

      expect(keys(), {'demo_outbox.local_ids:616461'});
      expect(await LocalIdStore(storage).read(ada), {1: 2});
    });

    test('the in-process server', () async {
      final server = await ChatServer$Fake.load(
        storage,
        seed: TestAccount.seed,
      );
      server
        ..open(ada, nextId: 5)
        ..postPeer(ada);
      await pumpEventQueue();

      expect(storage.entries['demo_server:chats']?.value, contains('"ada":{'));
      final next = await ChatServer$Fake.load(storage, seed: TestAccount.seed);
      expect(next.history(ada).single.id, 5);
    });
  });

  test('a notification carries the chat as its text', () {
    final payload = const NoticePayload(CachedChatId(remote), 41).encode();

    expect(payload, '{"c":"backend.3","m":41}');
    expect(NoticePayload.decode(payload)?.chat, remote);
  });

  test('an id of the account, of the outbox or of the backend is the same '
      'chat', () {
    expect(const ChatId.ofAccount(CachedChatId('ada')), ada);
    expect(const ChatId.ofOutbox(outbox.ChatId('ada')), ada);
    expect(const ChatId.ofBackend(3), remote);
    expect(remote.backendId, 3);
    // Another source's chat has no number, whatever it looks like.
    expect(ada.backendId, isNull);
    expect(const ChatId('backend.x').backendId, isNull);
  });
}
