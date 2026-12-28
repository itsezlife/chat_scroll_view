import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_change.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_log.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_send.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;

import '../../support/test_account.dart';

void main() {
  const chat = ChatId('c1');

  ChatServerSend sendOf(
    String clientMessageId, {
    int? proposedId,
    List<String> itemIds = const [],
    String body = 'hi',
  }) => ChatServerSend(
    chatId: chat,
    clientMessageId: clientMessageId,
    proposedId: proposedId,
    sender: 'me',
    body: body,
    itemIds: itemIds,
  );

  group('accept-if-next', () {
    test('a send proposing the next id is stored there and echoed', () {
      fakeAsync((async) {
        final server = ChatServer$Fake(seed: TestAccount.seed)
          ..open(chat, nextId: 10);
        final delivered = <ChatServerMessage>[];
        server.deliveries(chat).listen(delivered.add);

        ChatServerAnswer? answer;
        server.send(sendOf('m1', proposedId: 10)).then((a) => answer = a);
        async.flushMicrotasks();

        expect(
          answer,
          isA<ChatServerAnswer$Accepted>()
              .having((a) => a.message.id, 'id', 10)
              .having((a) => a.missing, 'missing', isEmpty),
        );
        expect(server.nextIdOf(chat), 11);
        async.elapse(Duration.zero);
        expect(delivered.single.clientMessageId, 'm1');
      });
    });

    test('a send proposing a taken id is a conflict naming the next id and '
        'the messages the client lacks', () async {
      final server = ChatServer$Fake(seed: TestAccount.seed)
        ..open(chat, nextId: 10);
      final peer = server.postPeer(chat);

      final answer = await server.send(sendOf('m1', proposedId: 10));

      expect(
        answer,
        isA<ChatServerAnswer$Conflict>()
            .having((a) => a.nextId, 'nextId', 11)
            .having((a) => a.missing, 'missing', [peer]),
      );
      expect(server.nextIdOf(chat), 11);
    });

    test('a send with no proposal takes the next id', () async {
      final server = ChatServer$Fake(seed: TestAccount.seed)
        ..open(chat, nextId: 3);

      final answer = await server.send(sendOf('m1'));

      expect(
        answer,
        isA<ChatServerAnswer$Accepted>().having((a) => a.message.id, 'id', 3),
      );
    });

    test('the same client message id sent again answers the stored message '
        '(an idempotent replay)', () async {
      final server = ChatServer$Fake(seed: TestAccount.seed)
        ..open(chat, nextId: 10);
      await server.send(sendOf('m1', proposedId: 10));

      final again = await server.send(sendOf('m1', proposedId: 11));

      expect(
        again,
        isA<ChatServerAnswer$Accepted>().having((a) => a.message.id, 'id', 10),
      );
      expect(server.nextIdOf(chat), 11);
    });
  });

  group('scripts', () {
    test('reject, deny and reupload answer the next send once', () async {
      final server = ChatServer$Fake(seed: TestAccount.seed)
        ..open(chat, nextId: 0);

      server.script(chat, ChatServerScript.reject);
      expect(
        await server.send(sendOf('a', proposedId: 0)),
        isA<ChatServerAnswer$Rejected>(),
      );
      server.script(chat, ChatServerScript.deny);
      expect(
        await server.send(sendOf('b', proposedId: 0)),
        isA<ChatServerAnswer$Denied>(),
      );
      server.script(chat, ChatServerScript.reupload);
      expect(
        await server.send(sendOf('c', proposedId: 0, itemIds: ['c:0'])),
        isA<ChatServerAnswer$Reupload>().having((a) => a.itemIds, 'ids', {
          'c:0',
        }),
      );
      expect(
        await server.send(sendOf('c', proposedId: 0, itemIds: ['c:0'])),
        isA<ChatServerAnswer$Accepted>().having((a) => a.message.id, 'id', 0),
      );
    });

    test('conflict puts a peer message first, unseen until after the '
        'answer', () {
      fakeAsync((async) {
        final server = ChatServer$Fake(seed: TestAccount.seed)
          ..open(chat, nextId: 5);
        final delivered = <ChatServerMessage>[];
        server.deliveries(chat).listen(delivered.add);
        server.script(chat, ChatServerScript.conflict);

        ChatServerAnswer? answer;
        server.send(sendOf('m', proposedId: 5)).then((a) => answer = a);
        async.flushMicrotasks();

        expect(
          answer,
          isA<ChatServerAnswer$Conflict>()
              .having((a) => a.nextId, 'nextId', 6)
              .having((a) => [for (final m in a.missing) m.id], 'missing', [5]),
        );
        async.elapse(Duration.zero);
        expect([for (final m in delivered) m.id], [5]);
      });
    });

    test(
      'replay stores the message past a peer and answers it at that id',
      () async {
        final server = ChatServer$Fake(seed: TestAccount.seed)
          ..open(chat, nextId: 5);
        server.script(chat, ChatServerScript.replay);

        final answer = await server.send(sendOf('m', proposedId: 5));

        expect(
          answer,
          isA<ChatServerAnswer$Accepted>()
              .having((a) => a.message.id, 'id', 6)
              .having((a) => [for (final m in a.missing) m.id], 'missing', [5]),
        );
      },
    );

    test('peer, armed, posts a peer message once the next send starts '
        'uploading', () {
      fakeAsync((async) {
        final server = ChatServer$Fake(
          seed: TestAccount.seed,
          peerDelay: const Duration(seconds: 1),
        )..open(chat, nextId: 5);
        final delivered = <ChatServerMessage>[];
        server.deliveries(chat).listen(delivered.add);
        server.script(chat, ChatServerScript.peer);

        server.sendStarted(chat, 'm');
        async.elapse(const Duration(milliseconds: 900));
        expect(delivered, isEmpty);
        async.elapse(const Duration(milliseconds: 200));

        expect(delivered.single.id, 5);
        expect(delivered.single.clientMessageId, isNull);
        server.sendStarted(chat, 'n');
        async.elapse(const Duration(seconds: 2));
        expect(delivered, hasLength(1));
      });
    });

    test('every scripted event is reported as fakeServer, with the chat and '
        'the message it acted on', () async {
      final diagnostics = RecordingDiagnostics.install();
      final server = ChatServer$Fake(seed: TestAccount.seed)
        ..open(chat, nextId: 0);

      for (final script in [
        ChatServerScript.reject,
        ChatServerScript.deny,
        ChatServerScript.conflict,
      ]) {
        server.script(chat, script);
        await server.send(sendOf(script.name, proposedId: 0));
      }

      final events = diagnostics.events
          .where((e) => e.op == ChatServerOp.fakeServer)
          .toList();
      expect(
        [for (final e in events) e.fields['event']],
        ['reject', 'deny', 'conflict'],
      );
      expect(
        events.every((e) => e.category == ChatEventCategory.outbox),
        isTrue,
      );
      expect(events.first.correlation.chatId, chat);
      expect(events.first.correlation.clientMessageId, 'reject');
      expect(
        events.every((e) => !'${e.fields}'.contains('hi')),
        isTrue,
        reason: 'no message text in an event',
      );
    });
  });

  test('a peer reads what the user sent after the read delay: the second '
      'check', () {
    fakeAsync((async) {
      final server = ChatServer$Fake(
        seed: TestAccount.seed,
        readDelay: const Duration(seconds: 2),
      )..open(chat, nextId: 0);
      unawaited(server.send(sendOf('m', proposedId: 0)));
      async.flushMicrotasks();
      expect(server.readUpTo(chat).value, isNull);

      async.elapse(const Duration(seconds: 2));

      expect(server.readUpTo(chat).value, 0);
    });
  });

  test('a peer hears a voice the user sent a while after they read it, and '
      'nothing else is opened', () {
    fakeAsync((async) {
      final server = ChatServer$Fake(
        seed: TestAccount.seed,
        readDelay: const Duration(seconds: 2),
      )..open(chat, nextId: 0);
      ChatServerSend media(String id, MediaItemKind kind) => ChatServerSend(
        chatId: chat,
        clientMessageId: id,
        sender: 'me',
        body: '',
        media: {
          'item:a': const OutgoingMediaItemCodec().encode(
            OutgoingMediaItem(mediaKey: MediaKey.remote(id), kind: kind),
          ),
        },
      );
      for (final send in [
        media('voice', MediaItemKind.voice),
        media('photo', MediaItemKind.photo),
        media('round', MediaItemKind.round),
        sendOf('text'),
      ]) {
        unawaited(server.send(send));
        async.flushMicrotasks();
      }

      async.elapse(const Duration(seconds: 2));
      expect(server.readUpTo(chat).value, 3);
      expect(server.openedIn(chat), isEmpty);

      async.elapse(const Duration(seconds: 2));
      expect(server.openedIn(chat).keys, {0, 2});
      server.dispose();
    });
  });

  test('what goes once opened is opened by whom it was sent to only when '
      'asked for', () {
    fakeAsync((async) {
      final server = ChatServer$Fake(
        seed: TestAccount.seed,
        readDelay: const Duration(seconds: 2),
      )..open(chat, nextId: 0);
      unawaited(
        server.send(
          ChatServerSend(
            chatId: chat,
            clientMessageId: 'once',
            sender: 'me',
            body: '',
            media: {
              'item:a': const OutgoingMediaItemCodec().encode(
                const OutgoingMediaItem(
                  mediaKey: MediaKey.remote('once'),
                  kind: MediaItemKind.voice,
                  lifetime: MediaLifetime.once,
                ),
              ),
            },
          ),
        ),
      );
      async.elapse(const Duration(minutes: 1));
      expect(server.readUpTo(chat).value, 0);
      expect(server.openedIn(chat), isEmpty);

      server.peerOpensOnce(chat);
      expect(server.openedIn(chat).keys, {0});
      server.dispose();
    });
  });

  test('two messages whose extras differ only in key order are equal', () {
    ChatServerMessage at(Map<String, Object?> extras) => ChatServerMessage(
      id: 4,
      sender: 'me',
      body: 'hi',
      sentAt: DateTime.utc(2026),
      extras: extras,
    );
    final a = at({
      'invertMedia': true,
      'linkPreview': {'url': 'https://example.com', 'media': 'auto'},
    });
    final b = at({
      'linkPreview': {'media': 'auto', 'url': 'https://example.com'},
      'invertMedia': true,
    });

    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(at({'invertMedia': false})));
  });

  group('stored form', () {
    const codec = ChatServerMessageCodec();

    test('a message round-trips through its stored row', () {
      final message = ChatServerMessage(
        id: 4,
        sender: 'me',
        body: 'hi',
        extras: const {'invertMedia': true},
        clientMessageId: 'm',
        sentAt: DateTime.utc(2026, 11, 28, 10),
      );

      expect(codec.decode(codec.encode(message)), message);
    });

    // As the account's log left it in the caches on devices.
    const body =
        '{"id":11,"sender":"me",'
        r'"body":"привет\"**all**\"\n😀",'
        '"sentAt":1796117400000000,"extras":{"invertMedia":true},'
        '"clientMessageId":"c-1","media":{"item:1.0":{"key":"r:local:a",'
        '"kind":"photo","w":4}},"editedAt":1796117460000000}';

    test('the body of a row kept on devices decodes, and is written the '
        'same', () {
      final message = ChatServerBody().tryDecode(body)!;

      expect(message.id, 11);
      expect(message.body, 'привет"**all**"\n😀');
      expect(message.sentAt, DateTime.utc(2026, 12, 1, 9, 30));
      expect(message.media['item:1.0'], {
        'key': 'r:local:a',
        'kind': 'photo',
        'w': 4,
      });
      expect(ChatServerBody().codec.decode(body), message);
      expect(ChatServerBody().codec.encode(message), body);
    });

    test('a body in the app\'s own form is not the server\'s', () {
      expect(
        ChatServerBody().tryDecode('{"v":3,"kind":"user","content":"x"}'),
        isNull,
      );
      expect(() => ChatServerBody().tryDecode('nope'), throwsFormatException);
    });

    test('a row missing a field throws a FormatException naming it', () {
      expect(
        () => codec.decode({'id': 1, 'sender': 'a', 'body': 'b'}),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('sentAt'),
          ),
        ),
      );
    });
  });

  group('the changes since a cursor', () {
    test('are the messages stored, edited or deleted after it, each once; '
        'not another run\'s', () {
      var at = DateTime.utc(2026);
      final server = ChatServer$Fake(seed: TestAccount.seed, now: () => at)
        ..open(chat, nextId: 10)
        ..open(const ChatId('other'), nextId: 10);
      addTearDown(server.dispose);
      final before = server.changesCursor;
      server
        ..postPeer(chat)
        ..editMessage(chat, 10, body: 'Edited')
        ..deleteMessages(chat, [3])
        ..postPeer(const ChatId('other'));

      expect(server.changedSince(chat, before), {10, 3});
      expect(server.changedSince(chat, server.changesCursor), isEmpty);
      expect(server.changedSince(chat, null), isNull);

      at = at.add(const Duration(hours: 1));
      final next = ChatServer$Fake(seed: TestAccount.seed, now: () => at);
      addTearDown(next.dispose);
      expect(next.changedSince(chat, before), isNull);
    });
  });

  group('kept in a store', () {
    test('the time its chats are dated from is the first run\'s', () async {
      final storage = FakeKeyValueStore();
      final first = await ChatServer$Fake.load(
        storage,
        seed: TestAccount.seed,
        now: () => DateTime.utc(2026),
      );
      await pumpEventQueue();
      first.dispose();
      final second = await ChatServer$Fake.load(
        storage,
        seed: TestAccount.seed,
        now: () => DateTime.utc(2027),
      );
      addTearDown(second.dispose);

      expect(first.seededAt, DateTime.utc(2026));
      expect(second.seededAt, DateTime.utc(2026));
    });

    test('a loaded server has the chats an earlier one stored, its media '
        'and read mark, and numbers on after them', () async {
      final storage = FakeKeyValueStore();
      final first = await ChatServer$Fake.load(storage, seed: TestAccount.seed)
        ..open(chat, nextId: 10);
      final answer = await first.send(
        const ChatServerSend(
          chatId: chat,
          clientMessageId: 'm1',
          sender: 'me',
          body: 'hi',
          itemIds: ['item:m1:0'],
          media: {
            'item:m1:0': {'key': 'k', 'kind': 'photo'},
          },
        ),
      );
      first
        ..markRead(chat, 10)
        ..dispose();
      await pumpEventQueue();

      final second = await ChatServer$Fake.load(
        storage,
        seed: TestAccount.seed,
      );
      addTearDown(second.dispose);
      second.open(chat, nextId: 0);

      expect(second.history(chat), [
        (answer as ChatServerAnswer$Accepted).message,
      ]);
      expect(second.history(chat).single.media.keys, ['item:m1:0']);
      expect(second.readUpTo(chat).value, 10);
      expect(second.nextIdOf(chat), 11);
      // Idempotent by the client message id across the restart too.
      final again = await second.send(sendOf('m1'));
      expect((again as ChatServerAnswer$Accepted).message.id, 10);
    });

    test('the reactions outlive the server, and whether the user saw '
        'them', () async {
      const heart = Reaction.emoji('❤️');
      final storage = FakeKeyValueStore();
      final first = await ChatServer$Fake.load(storage, seed: TestAccount.seed)
        ..open(chat, nextId: 10)
        ..react(
          chat,
          3,
          user: const UserId(7),
          reactions: const [heart],
          unread: true,
        )
        ..applyReactions(chat, 3, const [heart]);
      final shown = first.reactionsOf(chat, 3);
      expect(shown!.countOf(heart)!.count, 2);
      first.dispose();
      await pumpEventQueue();

      final second = await ChatServer$Fake.load(
        storage,
        seed: TestAccount.seed,
      );
      addTearDown(second.dispose);
      second.open(chat, nextId: 0);
      expect(second.reactionsOf(chat, 3), shown);
      expect(second.unreadReactionsIn(chat), 1);
    });

    test('what was opened outlives the server, until it is deleted', () async {
      final storage = FakeKeyValueStore();
      final first = await ChatServer$Fake.load(storage, seed: TestAccount.seed)
        ..open(chat, nextId: 10)
        ..openContent(chat, [3, 4])
        ..deleteMessages(chat, [4]);
      first.dispose();
      await pumpEventQueue();

      final second = await ChatServer$Fake.load(
        storage,
        seed: TestAccount.seed,
      );
      addTearDown(second.dispose);

      expect(second.isContentOpened(chat, 3), isTrue);
      expect(second.openedIn(chat), first.openedIn(chat));
      expect(second.openedIn(chat).keys, {3});
    });

    test('deletes and edits outlive the server: a stored message changes '
        'in place, one it does not store is kept as a change', () async {
      final storage = FakeKeyValueStore();
      final first =
          await ChatServer$Fake.load(
              storage,
              seed: TestAccount.seed,
              now: () => DateTime.utc(2026, 12),
            )
            ..open(chat, nextId: 10);
      await first.send(sendOf('kept', body: 'kept'));
      await first.send(sendOf('gone'));
      await first.send(
        const ChatServerSend(
          chatId: chat,
          clientMessageId: 'album',
          sender: 'me',
          body: 'album',
          media: {
            'item:a': {'key': 'a'},
            'item:b': {'key': 'b'},
          },
        ),
      );
      first
        ..deleteMessages(chat, [11, 3])
        ..editMessage(chat, 10, body: 'kept, edited')
        ..editMessage(chat, 12, removedItems: {'item:a'})
        ..editMessage(chat, 4, body: 'shipped, edited')
        ..dispose();
      await pumpEventQueue();

      final second = await ChatServer$Fake.load(
        storage,
        seed: TestAccount.seed,
      );
      addTearDown(second.dispose);

      expect(second.history(chat).map((message) => message.id), [10, 12]);
      final edited = second.history(chat).first;
      expect(edited.body, 'kept, edited');
      expect(edited.editedAt, DateTime.utc(2026, 12));
      expect(second.history(chat).last.media.keys, ['item:b']);
      expect(second.history(chat).last.body, 'album');
      final changes = second.historyChanges(chat);
      expect(changes.isDeleted(3), isTrue);
      expect(changes.isDeleted(4), isFalse);
      expect(
        changes.all[4],
        HistoryChange.revised(
          editedAt: DateTime.utc(2026, 12),
          body: 'shipped, edited',
        ),
      );
      expect(second.nextIdOf(chat), 13, reason: 'a delete frees no id');
      // A deleted message's client message id is forgotten: sent again,
      // it is a new message.
      final again = await second.send(sendOf('gone'));
      expect((again as ChatServerAnswer$Accepted).message.id, 13);
    });

    test('a stored value that does not decode starts it empty', () async {
      final storage = FakeKeyValueStore();
      await storage.write(
        ChatServer$Fake.namespace,
        'chats',
        const StoredValue('not json', version: ChatServerStateCodec.version),
      );

      final server = await ChatServer$Fake.load(
        storage,
        seed: TestAccount.seed,
      );
      addTearDown(server.dispose);

      expect(server.history(chat), isEmpty);
    });

    test('a state kept on devices decodes, and is written the same', () {
      const kept =
          '{"ada":{"nextId":12,"readUpTo":10,"messages":[{"id":11,'
          r'"sender":"me","body":"привет\n😀","sentAt":1796117400000000}],'
          '"changes":{"0":{"kind":"deleted"},"1":{"kind":"revised",'
          '"editedAt":1796117400000000,"removedItems":["item:1.0"]}},'
          '"reactions":{"3":[{"user":7,"reaction":"unicode:1F44D",'
          '"at":1796117400000000,"mine":true}],"11":[{"user":8,'
          '"reaction":"unicode:2764-FE0F","at":1796117400000000,'
          '"unread":true}]}},"grace":{"nextId":0,"messages":[]}}';
      const codec = ChatServerStateCodec();

      final state = codec.decode(kept);

      final ada = state[const ChatId('ada')]!;
      expect((ada.nextId, ada.readUpTo), (12, 10));
      expect(ada.messages.single.body, 'привет\n😀');
      expect(ada.changes.keys, [0, 1]);
      expect(ada.reactions.keys, ['3', '11']);
      expect(state[const ChatId('grace')], const ChatServerLog(nextId: 0));
      expect(codec.encode(state), kept);
      expect(codec.decode(kept)[const ChatId('ada')], ada);
      expect(codec.decode(kept)[const ChatId('ada')].hashCode, ada.hashCode);
    });

    test('what was opened is told with when, by the server\'s clock', () async {
      final now = DateTime.utc(2026, 1, 1, 12);
      final server = ChatServer$Fake(seed: TestAccount.seed, now: () => now)
        ..open(chat, nextId: 10);
      addTearDown(server.dispose);
      server.clockOffset.value = const Duration(hours: 1);
      final told = <ChatServerChange>[];
      final telling = server.changes.listen(told.add);
      addTearDown(telling.cancel);
      server
        ..openContent(chat, [3])
        ..openContent(chat, [3]);
      await pumpEventQueue();

      final at = now.add(const Duration(hours: 1));
      expect(
        told.single,
        isA<ChatServerChange$ContentOpened>()
            .having((change) => change.ids, 'ids', [3])
            .having((change) => change.at, 'at', at),
      );
      expect(server.marksOf(chat, 3).contentOpenedAt, at);
    });

    test('what was opened is kept in order, and a bad value is named', () {
      const codec = ChatServerStateCodec();
      final text = codec.encode({
        chat: ChatServerLog(
          nextId: 3,
          opened: {2: DateTime.utc(1970, 1, 1, 0, 0, 1), 1: null},
        ),
      });

      expect(
        text,
        '{"$chat":{"nextId":3,"messages":[],"opened":[1,[2,1000000]]}}',
      );
      expect(codec.decode(text)[chat]!.opened, {
        1: null,
        2: DateTime.utc(1970, 1, 1, 0, 0, 1),
      });
      expect(
        () => codec.decode(text.replaceFirst('[1,[2,1000000]]', '["1"]')),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('"opened"'),
          ),
        ),
      );
    });

    test('the state codec round-trips and names a bad field', () {
      const codec = ChatServerStateCodec();
      final state = {
        chat: ChatServerLog(
          nextId: 3,
          readUpTo: 1,
          messages: [
            ChatServerMessage(
              id: 2,
              sender: 'me',
              body: 'b',
              sentAt: DateTime.utc(2026),
              editedAt: DateTime.utc(2026, 2),
            ),
          ],
          changes: {
            0: const HistoryChange.deleted(),
            1: HistoryChange.revised(
              editedAt: DateTime.utc(2026, 3),
              removedItems: const {'item:1.0'},
            ),
          },
        ),
      };

      expect(codec.decode(codec.encode(state)), state);
      // A state written before the changes were kept reads with none.
      expect(
        codec.decode('{"c1": {"nextId": 3, "messages": []}}')[chat]!.changes,
        isEmpty,
      );
      expect(
        () => codec.decode(
          '{"c1": {"nextId": 3, "messages": [], "changes": {"x": {}}}}',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('changes'),
          ),
        ),
      );
      expect(
        () => codec.decode('{"c1": {"nextId": "x", "messages": []}}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('nextId'),
          ),
        ),
      );
    });
  });

  group('server clock offset', () {
    final device = DateTime.utc(2026, 12, 1, 12);

    test('the server dates what it stores and its edits by its clock, '
        'the device time moved by the offset', () async {
      final server = ChatServer$Fake(seed: TestAccount.seed, now: () => device)
        ..open(chat, nextId: 0)
        ..clockOffset.value = const Duration(minutes: -5);

      final answer = await server.send(sendOf('m1', proposedId: 0));
      final peer = server.postPeer(chat);
      server.editMessage(chat, 0, body: 'edited');

      expect(
        (answer as ChatServerAnswer$Accepted).message.sentAt,
        DateTime.utc(2026, 12, 1, 11, 55),
      );
      expect(peer.sentAt, DateTime.utc(2026, 12, 1, 11, 55));
      expect(
        server.history(chat).first.editedAt,
        DateTime.utc(2026, 12, 1, 11, 55),
      );
    });

    test('the offset starts at zero', () async {
      final server = ChatServer$Fake(seed: TestAccount.seed, now: () => device)
        ..open(chat, nextId: 0);

      final answer = await server.send(sendOf('m1', proposedId: 0));

      expect(server.clockOffset.value, Duration.zero);
      expect((answer as ChatServerAnswer$Accepted).message.sentAt, device);
    });

    test(
      'a loaded server keeps the offset an earlier one was set to',
      () async {
        final storage = FakeKeyValueStore();
        final first = await ChatServer$Fake.load(
          storage,
          seed: TestAccount.seed,
          now: () => device,
        );
        first.clockOffset.value = const Duration(minutes: 5);
        await pumpEventQueue();
        first.dispose();

        final second = await ChatServer$Fake.load(
          storage,
          seed: TestAccount.seed,
          now: () => device,
        );
        addTearDown(second.dispose);
        second.open(chat, nextId: 0);

        expect(second.clockOffset.value, const Duration(minutes: 5));
        final answer = await second.send(sendOf('m1', proposedId: 0));
        expect(
          (answer as ChatServerAnswer$Accepted).message.sentAt,
          DateTime.utc(2026, 12, 1, 12, 5),
        );
      },
    );
  });

  group('held answer', () {
    test('holdAnswer, armed, makes the next send wait answerHold before '
        'its answer, once', () {
      fakeAsync((async) {
        final server =
            ChatServer$Fake(
                seed: TestAccount.seed,
                answerHold: const Duration(seconds: 20),
              )
              ..open(chat, nextId: 0)
              ..script(chat, ChatServerScript.holdAnswer);

        ChatServerAnswer? first;
        server.send(sendOf('m1', proposedId: 0)).then((a) => first = a);
        async.elapse(const Duration(seconds: 19));
        expect(first, isNull, reason: 'held');
        expect(server.armedOf(chat), isNull, reason: 'played once');

        async.elapse(const Duration(seconds: 1));
        expect(first, isA<ChatServerAnswer$Accepted>());

        ChatServerAnswer? second;
        server.send(sendOf('m2', proposedId: 1)).then((a) => second = a);
        async.flushMicrotasks();
        expect(
          second,
          isA<ChatServerAnswer$Accepted>(),
          reason: 'not held again',
        );
      });
    });

    test('the server holds the answer twenty seconds by default', () {
      expect(
        ChatServer$Fake(seed: TestAccount.seed).answerHold,
        const Duration(seconds: 20),
      );
    });
  });
}
