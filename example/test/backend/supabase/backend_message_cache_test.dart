import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/message_changes_source_supabase.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/backend_transport_fake.dart';
import '../../support/test_history.dart';

void main() {
  group('the backend chat over the message cache', () {
    late FakeMessageCache cache;
    late _Server server;

    setUp(() {
      cache = FakeMessageCache();
      server = _Server()
        ..messages.addAll({for (var id = 1; id <= 70; id++) id: 'message $id'});
    });

    Future<ChatHistory> open() =>
        TestHistory.connect(server.client, cache: cache);

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    test('a chat read online opens offline after a restart: its known span, '
        'the spans it read and its open window come from the cache', () async {
      final online = await open();
      await online.fetchRange(fromId: 0, toId: 63);
      await online.fetchRange(fromId: 64, toId: 127);
      await settle();
      online.dispose();

      server.offline = true;
      final offline = await open();
      addTearDown(offline.dispose);

      expect(offline.newestKnownId, 70);
      expect(offline.reachedNewest, isTrue);
      final tail = await offline.fetchRange(fromId: 64, toId: 127);
      expect(tail.map((m) => m.id), [for (var id = 64; id <= 70; id++) id]);
      expect((tail.last as ChatMessage$User).content, 'message 70');
      final window = await offline.openWindow(46, 94);
      expect(window.map((m) => m.id).first, 46);
      expect(window.map((m) => m.id).last, 70);
    });

    test('online, a chat read before opens from the cache without waiting '
        'for the server, then reads the newest id again and refreshes the '
        'spans it shows', () async {
      final online = await open();
      await online.fetchRange(fromId: 64, toId: 127);
      await settle();
      online.dispose();

      server
        ..send(71, 'sent while away')
        ..edit(65, 'edited while away');
      final slow = server.stall = Completer<void>();
      final reopened = await TestHistory.connect(
        server.client,
        cache: cache,
        deadline: const Duration(milliseconds: 20),
      ).timeout(const Duration(seconds: 1));
      addTearDown(reopened.dispose);

      expect(reopened.newestKnownId, 70, reason: 'the cached span');
      final served = await reopened.fetchRange(fromId: 64, toId: 127);
      expect(served.map((m) => m.id).last, 70);

      server.stall = null;
      slow.complete();
      await settle();
      expect(reopened.newestKnownId, 71);
      final refetched = await reopened.fetchRange(fromId: 64, toId: 127);
      expect(
        refetched
            .whereType<ChatMessage$User>()
            .firstWhere((m) => m.id == 65)
            .content,
        'edited while away',
      );
    });

    test("a span read from the server keeps its messages' reactions, in the "
        'chat and in the cache', () async {
      const heart = Reaction.emoji('❤️');
      server.react(70, {
        'counts': [
          {'reaction': heart.key.encoded, 'count': 2, 'chosen_order': 0},
        ],
        'recent': <Object?>[],
        'can_see_list': true,
      });
      final online = await open();
      Map<Reaction, int> countsOf(MessageReactions? reactions) => {
        for (final ReactionCount(:reaction, :count)
            in reactions?.counts ?? const [])
          reaction: count,
      };

      final read = await online.fetchRange(fromId: 64, toId: 127);
      expect(countsOf((read.last as ChatMessage$User).reactions), {heart: 2});
      expect((read.first as ChatMessage$User).reactions, isNull);
      await settle();
      online.dispose();

      server.offline = true;
      final offline = await open();
      addTearDown(offline.dispose);
      final cached = await offline.fetchRange(fromId: 64, toId: 127);
      expect(countsOf((cached.last as ChatMessage$User).reactions), {heart: 2});
    });

    test('a server that answers within the open\'s deadline opens the chat '
        'as before, with nothing cached too', () async {
      final fresh = await open();
      addTearDown(fresh.dispose);
      expect(fresh.newestKnownId, 70);
      expect(fresh.openedFromCache, isFalse);
    });

    test('a span never read fails offline as before', () async {
      final online = await open();
      await online.fetchRange(fromId: 64, toId: 127);
      await settle();
      online.dispose();

      server.offline = true;
      final offline = await open();
      addTearDown(offline.dispose);

      await expectLater(
        offline.fetchRange(fromId: 0, toId: 63),
        throwsA(isA<ChatHistoryUnreachable>()),
      );
    });

    test('an edit and a delete made on the server while away show after '
        'the refresh', () async {
      final first = await open();
      await first.fetchRange(fromId: 64, toId: 127);
      await settle();
      first.dispose();

      server
        ..messages[65] = 'edited'
        ..messages.remove(66);
      final second = await open();
      addTearDown(second.dispose);
      final served = await second.fetchRange(fromId: 64, toId: 127);
      expect(served.map((m) => m.id), contains(66), reason: 'from the cache');
      await settle();

      final refetched = await second.fetchRange(fromId: 64, toId: 127);
      expect(refetched.map((m) => m.id), isNot(contains(66)));
      expect(
        refetched
            .whereType<ChatMessage$User>()
            .firstWhere((m) => m.id == 65)
            .content,
        'edited',
      );
    });

    test('offline with nothing cached, the connect fails', () async {
      server.offline = true;

      await expectLater(open(), throwsA(isA<ChatHistoryUnreachable>()));
    });

    test('a refusal fails the connect even with a cache', () async {
      final online = await open();
      await settle();
      online.dispose();

      server.refuse = true;

      await expectLater(open(), throwsA(isA<BackendFailure$Refused>()));
    });

    test('a message account sync writes reaches the open chat from the '
        'cache: its end moves to it', () async {
      final log = FakeSyncSource();
      final engine = SyncEngine(
        source: log,
        store: FakeSyncStore(messages: cache),
      )..launched();
      addTearDown(engine.dispose);
      await settle();
      final source = await TestHistory.connect(
        server.client,
        cache: cache,
        sync: engine,
      );
      addTearDown(source.dispose);

      log.append([
        SyncUpdate.newMessage(
          source.chat,
          const ChatMessageCacheCodec().encode(
            ChatMessage$User(
              id: 71,
              sender: 'user2',
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
              content: 'live',
            ),
          ),
          preview: MessagePreview.text('live'),
        ),
      ]);
      await settle();

      expect(source.newestKnownId, 71);
      expect(
        (await cache.read(source.chat, 64, 127)).messages.map((m) => m.id),
        [71],
      );
    });
  });

  group('the catch-up after a reconnect', () {
    late FakeMessageCache cache;
    late _Server server;
    late MessageCatchUp catchUp;
    const chat = CachedChatId('backend.1');

    setUp(() {
      cache = FakeMessageCache();
      server = _Server()
        ..messages.addAll({for (var id = 1; id <= 70; id++) id: 'message $id'});
      catchUp = MessageCatchUp(
        cache: cache,
        server: MessageChangesSource$Supabase(server.client),
      );
    });

    Future<ChatHistory> open() =>
        TestHistory.connect(server.client, cache: cache, catchUp: catchUp);

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    Future<Map<int, String>> cached() async => {
      for (final row in (await cache.read(chat, 0, 127)).messages)
        row.id: (const ChatMessageCacheCodec().decode(row) as ChatMessage$User)
            .content,
    };

    test('a chat read before catches up while closed, and reads the server\'s '
        'edits, deletes and new messages offline after', () async {
      final first = await open();
      await first.fetchRange(fromId: 64, toId: 127);
      await settle();
      first.dispose();
      await catchUp.run([chat]);
      expect(await cache.readCursor(chat), isNotNull, reason: 'first cursor');

      server
        ..edit(65, 'edited')
        ..remove(66)
        ..send(71, 'new');
      final outcomes = await catchUp.run(await cache.readChats());

      expect(outcomes, {
        chat: const CatchUpOutcome.applied(upserted: {65, 71}, deleted: {66}),
      });
      final rows = await cached();
      expect(rows[65], 'edited');
      expect(rows.containsKey(66), isFalse);
      expect(rows[71], 'new');
    });

    test('an open chat shows the changes at once, from the cache', () async {
      await catchUp.run([chat]);
      final source = await open();
      addTearDown(source.dispose);
      await source.fetchRange(fromId: 64, toId: 127);
      await settle();
      server
        ..edit(65, 'edited')
        ..remove(66);

      await catchUp.run([chat]);
      server.offline = true;
      final shown = await source.fetchRange(fromId: 64, toId: 127);

      expect(shown.map((m) => m.id), isNot(contains(66)));
      expect(
        shown
            .whereType<ChatMessage$User>()
            .firstWhere((m) => m.id == 65)
            .content,
        'edited',
      );
    });

    test(
      'too far keeps every row and the cursor moves to the server\'s',
      () async {
        final first = await open();
        await first.fetchRange(fromId: 64, toId: 127);
        await settle();
        first.dispose();
        await catchUp.run([chat]);
        server
          ..remove(66)
          ..forgetChanges();

        final outcomes = await catchUp.run([chat]);

        expect(outcomes, {chat: CatchUpOutcome.tooFar});
        expect((await cached()).containsKey(66), isTrue, reason: 'kept, stale');
        expect(await cache.readCursor(chat), server.head);
      },
    );

    test(
      'offline, the catch-up changes nothing and keeps the cursor',
      () async {
        await catchUp.run([chat]);
        final cursor = await cache.readCursor(chat);
        server
          ..edit(65, 'edited')
          ..offline = true;

        expect(await catchUp.run([chat]), {chat: CatchUpOutcome.unreachable});
        expect(await cache.readCursor(chat), cursor);
      },
    );

    test(
      'a refusal fails the catch-up; a transient slug is unreachable',
      () async {
        server.errorSlug = 'chat_not_found';
        expect((await catchUp.run([chat]))[chat], isA<CatchUpOutcome$Failed>());
        server.errorSlug = 'service_unavailable';
        expect(await catchUp.run([chat]), {chat: CatchUpOutcome.unreachable});
      },
    );

    test('the catch-up brings each message with its reactions', () async {
      await catchUp.run([chat]);
      server
        ..react(65, {
          'counts': [
            {'reaction': 'unicode:1F44D', 'count': 2, 'chosen_order': null},
          ],
          'recent': <Object?>[],
          'can_see_list': true,
        })
        ..edit(66, 'edited');

      await catchUp.run([chat]);

      final rows = (await cache.read(chat, 65, 66)).messages;
      expect(
        [for (final row in rows) row.reactions],
        [
          MessageReactions(const [
            ReactionCount(Reaction.emoji('\u{1F44D}'), count: 2),
          ], canSeeList: true),
          null,
        ],
      );
    });

    test('a message the server keeps as a tombstone reads as deleted, '
        'from a chunk and from the catch-up', () async {
      await catchUp.run([chat]);
      server.tombstone(65);

      final changes = await MessageChangesSource$Supabase(
        server.client,
      ).changesSince(chat, await cache.readCursor(chat));
      expect(
        (changes as MessageChanges$Since).changes.single,
        isA<MessageChange$Delete>().having((c) => c.id, 'id', 65),
      );

      final source = await open();
      addTearDown(source.dispose);
      final chunk = await source.fetchFromServer(fromId: 64, toId: 127);
      expect(chunk.map((m) => m.id), isNot(contains(65)));
    });
  });

  group('ChatMessageCacheCodec', () {
    const codec = ChatMessageCacheCodec();
    final time = DateTime.utc(2026, 3, 4, 5, 6, 7, 8, 9);

    test("keeps the message's reactions, the user's among them", () {
      const heart = Reaction.emoji('❤️');
      final reactions = MessageReactions(const [
        ReactionCount(heart, count: 2, chosenOrder: 0),
        ReactionCount(Reaction.emoji('👍'), count: 1),
      ]);
      final message = ChatMessage$User(
        id: 4,
        sender: 'ada',
        createdAt: time,
        updatedAt: time,
        content: 'hi',
        reactions: reactions,
      );

      final row = codec.encode(message);
      expect(row.reactions, reactions);
      expect((codec.decode(row) as ChatMessage$User).reactions, reactions);
      expect(
        (codec.decode(codec.encode(message.withReactions(null)))
                as ChatMessage$User)
            .reactions,
        isNull,
      );
    });

    test('round-trips a user message with its payload and protection', () {
      final message = ChatMessage$User(
        id: 4,
        sender: 'ada',
        senderId: const UserId(12),
        createdAt: time,
        updatedAt: time.add(const Duration(minutes: 1)),
        content: '**hi** there',
        isProtected: true,
        payload: const {'invertMedia': true},
      );

      final back = codec.decode(codec.encode(message)) as ChatMessage$User;

      expect(back.id, 4);
      expect(back.sender, 'ada');
      expect(back.senderId, const UserId(12));
      expect(back.createdAt, time);
      expect(back.updatedAt, time.add(const Duration(minutes: 1)));
      expect(back.content, '**hi** there');
      expect(back.isProtected, isTrue);
      expect(back.payload, {'invertMedia': true});
    });

    test('a row of the second version, written before the sender\'s id, is '
        'nobody known\'s', () {
      final row = CachedMessage(
        id: 3,
        sender: 'user2',
        createdAt: time,
        updatedAt: time,
        body: '{"v":2,"kind":"user","content":"old"}',
      );

      final back = codec.decode(row) as ChatMessage$User;

      expect(back.content, 'old');
      expect(back.senderId, isNull);
      expect(ChatMessageCacheCodec.senderIdOf(row), isNull);
    });

    test('the sender\'s id is read of a row alone too; one that is no whole '
        'number is refused', () {
      CachedMessage row(String id) => CachedMessage(
        id: 3,
        sender: 's',
        createdAt: time,
        updatedAt: time,
        body: '{"v":3,"kind":"user","content":"x","senderId":$id}',
      );

      expect(ChatMessageCacheCodec.senderIdOf(row('4')), const UserId(4));
      expect(() => codec.decode(row('"4"')), throwsFormatException);
    });

    test('round-trips a system message', () {
      final back = codec.decode(
        codec.encode(
          ChatMessage$System(
            id: 1,
            sender: 'system',
            createdAt: time,
            updatedAt: time,
            content: 'joined',
          ),
        ),
      );

      expect(back, isA<ChatMessage$System>());
      expect((back as ChatMessage$System).content, 'joined');
    });

    MediaItem photo(String id, {bool spoiler = false}) => MediaItem(
      id: MediaItemId(id),
      kind: MediaItemKind.photo,
      spoiler: spoiler,
      descriptor: ContentDescriptor(
        key: ContentKey.document('photo-$id'),
        mediaForm: MediaForm.still,
        size: const ContentSize(1280, 853),
        byteSize: 120400,
        preview: ContentPreview.raster(Uint8List.fromList([1, 2, 3, 4])),
      ),
    );

    test('round-trips a message with media: an album, a video and a file', () {
      final media = [
        photo('a'),
        photo('b', spoiler: true),
        MediaItem(
          id: const MediaItemId('v'),
          kind: MediaItemKind.video,
          descriptor: const ContentDescriptor(
            key: ContentKey.document('video'),
            mediaForm: MediaForm.video,
            size: ContentSize(1920, 1080),
            duration: Duration(seconds: 42),
            streamable: true,
          ),
        ),
        MediaItem(
          id: const MediaItemId('f'),
          kind: MediaItemKind.file,
          descriptor: const ContentDescriptor(
            key: ContentKey.document('file'),
            fileName: 'notes.pdf',
            byteSize: 2048,
            mimeType: 'application/pdf',
          ),
        ),
      ];
      final message = ChatMessage$User(
        id: 9,
        sender: 'ada',
        createdAt: time,
        updatedAt: time,
        content: 'trip',
        media: media,
      );

      final row = codec.encode(message);
      final back = codec.decode(row) as ChatMessage$User;

      expect((jsonDecode(row.body) as Map)['v'], ChatMessageCacheCodec.version);
      expect(back.media, media);
      expect(back.hasMedia, isTrue);
      expect(back.content, 'trip');
    });

    test('a body of this version kept on devices decodes, and is written '
        'the same', () {
      const body =
          r'{"v":3,"kind":"user","content":"привет\n😀","senderId":12,'
          '"protected":true,"payload":{"invertMedia":true},'
          '"media":[{"id":"item:a","kind":"photo",'
          '"descriptor":{"key":"document:photo","mediaForm":"still",'
          '"size":[1280,853],"byteSize":120400,'
          '"preview":{"raster":"AQID"}}}]}';

      final back =
          codec.decode(
                CachedMessage(
                  id: 4,
                  sender: 'ada',
                  createdAt: time,
                  updatedAt: time,
                  body: body,
                ),
              )
              as ChatMessage$User;

      expect(back.content, 'привет\n😀');
      expect(back.senderId, const UserId(12));
      expect(back.media.single.descriptor.byteSize, 120400);
      expect(codec.encode(back).body, body);
    });

    test('reads a row of the first version, written before media', () {
      final back =
          codec.decode(
                CachedMessage(
                  id: 3,
                  sender: 's',
                  createdAt: time,
                  updatedAt: time,
                  body:
                      '{"v":1,"kind":"user","content":"old","protected":true}',
                ),
              )
              as ChatMessage$User;

      expect(back.content, 'old');
      expect(back.isProtected, isTrue);
      expect(back.media, isEmpty);
    });

    test('a chunk with an album is served from the cache offline', () async {
      final cache = FakeMessageCache();
      final album = ChatMessage$User(
        id: 5,
        sender: 'ada',
        createdAt: time,
        updatedAt: time,
        content: '',
        media: [photo('a'), photo('b'), photo('c', spoiler: true)],
      );
      final online = _AlbumSource({
        5: album,
        6: ChatMessage$User(
          id: 6,
          sender: 'bob',
          createdAt: time,
          updatedAt: time,
          content: 'nice',
        ),
      })..useMessageCache(cache, chat: const CachedChatId('c'), codec: codec);
      await online.fetchRange(fromId: 0, toId: 63);
      await Future<void>.delayed(Duration.zero);
      online.dispose();

      final offline = _AlbumSource(null)
        ..useMessageCache(cache, chat: const CachedChatId('c'), codec: codec);
      addTearDown(offline.dispose);
      final served = await offline.fetchRange(fromId: 0, toId: 63);

      expect(served.map((m) => m.id), [5, 6]);
      expect((served.first as ChatMessage$User).media, album.media);
    });

    test('names the field of a body it cannot read', () {
      CachedMessage row(String body) => CachedMessage(
        id: 1,
        sender: 's',
        createdAt: time,
        updatedAt: time,
        body: body,
      );

      expect(
        () => codec.decode(row('{"v":4,"kind":"user","content":""}')),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('"v"'),
          ),
        ),
      );
      expect(
        () => codec.decode(row('{"v":1,"kind":"user"}')),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('"content"'),
          ),
        ),
      );
      expect(
        () => codec.decode(row('{"v":1,"kind":"bot","content":""}')),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('"kind"'),
          ),
        ),
      );
    });
  });
}

/// The demo backend's Edge Functions over [messages], which can be cut off
/// ([offline]), refuse the chat ([refuse]) or answer an error slug
/// ([errorSlug]). [edit], [remove], [send] and [tombstone] change it as
/// another client would, and log the change for `changes_since`, whose
/// cursor is the log's length; [forgetChanges] drops the log as a
/// retention window would.
final class _Server {
  final messages = <int, String>{};
  final _edits = <int, int>{};
  final _tombstones = <int>{};
  final _reactions = <int, Map<String, Object?>>{};
  final _log = <({int id, bool deleted})>[];
  int _forgotten = 0;
  bool offline = false;
  bool refuse = false;
  String? errorSlug;

  /// While set, every call waits for it: a server slow to answer.
  Completer<void>? stall;

  String get head => 'c${_log.length}';

  void edit(int id, String text) {
    messages[id] = text;
    _edits[id] = (_edits[id] ?? 0) + 1;
    _log.add((id: id, deleted: false));
  }

  void send(int id, String text) {
    messages[id] = text;
    _log.add((id: id, deleted: false));
  }

  void remove(int id) {
    messages.remove(id);
    _log.add((id: id, deleted: true));
  }

  /// A soft delete: the row stays, flagged DELETED, and is logged as an
  /// edit of the row (the server reports it as a delete).
  void tombstone(int id) {
    _tombstones.add(id);
    _log.add((id: id, deleted: false));
  }

  /// A change of [id]'s reactions, logged as a change of its row.
  void react(int id, Map<String, Object?> reactions) {
    _reactions[id] = reactions;
    _log.add((id: id, deleted: false));
  }

  void forgetChanges() => _forgotten = _log.length;

  Map<String, Object?> _json(int id) => {
    'id': id,
    'chat_id': 1,
    'sender_id': 1,
    'created_at': 1583108356 + id,
    'updated_at': 1583108356 + id + (_edits[id] ?? 0),
    'flags': _tombstones.contains(id) ? 2 : 0,
    'content': _tombstones.contains(id) ? '' : messages[id],
    'reactions': _reactions[id],
  };

  late final BackendClient client = BackendTransport$Fake(
    invoke: _invoke,
  ).client;

  Future<Map<String, dynamic>> _invoke(
    String name,
    Map<String, Object?> body,
  ) async {
    if (stall case final stall?) await stall.future;
    if (offline) {
      throw const BackendFailure.unreachable('offline');
    }
    if (refuse) {
      return {
        'error': {'slug': 'chat_not_found', 'message': 'missing'},
      };
    }
    if (errorSlug case final slug?) {
      return {
        'error': {'slug': slug, 'message': 'error'},
      };
    }
    final ids = messages.keys.toList()..sort();
    switch (name) {
      case 'load_chat':
        return {
          'chat': {
            'id': 1,
            'last_message': ids.isEmpty ? null : {'id': ids.last},
          },
        };
      case 'load_messages':
        final from = body['from_id']! as int;
        final to = body['to_id']! as int;
        return {
          'messages': [
            for (final id in ids)
              if (id >= from && id <= to) _json(id),
          ],
          'has_older': ids.isNotEmpty && ids.first < from,
          'has_newer': ids.isNotEmpty && ids.last > to,
          'oldest_id': ids.isEmpty ? null : ids.first,
          'newest_id': ids.isEmpty ? null : ids.last,
          'requested_from': from,
          'requested_to': to,
        };
      case 'changes_since':
        final since = switch (body['cursor']) {
          final String cursor => int.parse(cursor.substring(1)),
          _ => null,
        };
        if (since == null || since < _forgotten) {
          return {'changes': <Object?>[], 'cursor': head, 'too_far': true};
        }
        return {
          'changes': [
            for (final change in _log.skip(since))
              change.deleted
                  ? {'id': change.id, 'deleted': true}
                  : {
                      'id': change.id,
                      'deleted': false,
                      'message': _json(change.id),
                    },
          ],
          'cursor': head,
          'too_far': false,
        };
    }
    throw StateError('unexpected $name');
  }
}

/// A chat whose server holds [server], or is offline when it is null.
final class _AlbumSource extends ChatDataSource with CachedChatHistory {
  _AlbumSource(this.server);

  final Map<int, IChatMessage>? server;

  @override
  Future<List<IChatMessage>> fetchFromServer({
    required int fromId,
    required int toId,
  }) async => switch (server) {
    final server? => [
      for (final MapEntry(:key, :value) in server.entries)
        if (key >= fromId && key <= toId) value,
    ],
    null => throw const BackendFailure.unreachable('offline'),
  };
}
