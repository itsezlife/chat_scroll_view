import 'package:chat_scroll_view_example/src/common/models/chat_message.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/chat_message_cache_codec.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the backend chat over the message cache', () {
    late FakeMessageCache cache;
    late _Server server;

    setUp(() {
      cache = FakeMessageCache();
      server = _Server()
        ..messages.addAll({for (var id = 1; id <= 70; id++) id: 'message $id'});
    });

    Future<BackendChatDataSource> open() =>
        BackendChatDataSource.connectForTest(server.invoke, cache: cache);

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
      expect((tail.last as UserChatMessage).content, 'message 70');
      final window = await offline.openWindow(46, 94);
      expect(window.map((m) => m.id).first, 46);
      expect(window.map((m) => m.id).last, 70);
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
        throwsA(isA<BackendConnectionException>()),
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
            .whereType<UserChatMessage>()
            .firstWhere((m) => m.id == 65)
            .content,
        'edited',
      );
    });

    test('offline with nothing cached, the connect fails', () async {
      server.offline = true;

      await expectLater(open(), throwsA(isA<BackendConnectionException>()));
    });

    test('a refusal fails the connect even with a cache', () async {
      final online = await open();
      await settle();
      online.dispose();

      server.refuse = true;

      await expectLater(open(), throwsA(isA<BackendConnectionException>()));
    });

    test('a live message is kept', () async {
      final source = await open();
      addTearDown(source.dispose);

      source.applyRealtimeInsertForTest({
        'id': 71,
        'chat_id': 1,
        'sender_id': 2,
        'created_at': 1583108356,
        'updated_at': 1583108356,
        'content': 'live',
      });
      await settle();

      expect(
        (await cache.read(source.cacheId, 64, 127)).messages.map((m) => m.id),
        [71],
      );
    });
  });

  group('ChatMessageCacheCodec', () {
    const codec = ChatMessageCacheCodec();
    final time = DateTime.utc(2026, 3, 4, 5, 6, 7, 8, 9);

    test('round-trips a user message with its payload and protection', () {
      final message = UserChatMessage(
        id: 4,
        sender: 'ada',
        createdAt: time,
        updatedAt: time.add(const Duration(minutes: 1)),
        content: '**hi** there',
        isProtected: true,
        payload: const {'invertMedia': true},
      );

      final back = codec.decode(codec.encode(message)) as UserChatMessage;

      expect(back.id, 4);
      expect(back.sender, 'ada');
      expect(back.createdAt, time);
      expect(back.updatedAt, time.add(const Duration(minutes: 1)));
      expect(back.content, '**hi** there');
      expect(back.isProtected, isTrue);
      expect(back.payload, {'invertMedia': true});
    });

    test('round-trips a system message', () {
      final back = codec.decode(
        codec.encode(
          SystemChatMessage(
            id: 1,
            sender: 'system',
            createdAt: time,
            updatedAt: time,
            content: 'joined',
          ),
        ),
      );

      expect(back, isA<SystemChatMessage>());
      expect((back as SystemChatMessage).content, 'joined');
    });

    test('does not encode a message with media', () {
      final message = UserChatMessage(
        id: 1,
        sender: 's',
        createdAt: time,
        updatedAt: time,
        content: '',
        media: [
          MediaItem(
            id: const MediaItemId('p'),
            kind: MediaItemKind.photo,
            descriptor: const ContentDescriptor(
              key: ContentKey.document('photo'),
            ),
          ),
        ],
      );

      expect(() => codec.encode(message), throwsUnsupportedError);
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
        () => codec.decode(row('{"v":2,"kind":"user","content":""}')),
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
/// ([offline]) or refuse the chat ([refuse]).
final class _Server {
  final messages = <int, String>{};
  bool offline = false;
  bool refuse = false;

  Future<Map<String, dynamic>> invoke(
    String name,
    Map<String, dynamic> body,
  ) async {
    if (offline) {
      throw BackendConnectionException('offline', transient: true);
    }
    if (refuse) {
      return {
        'error': {'slug': 'chat_not_found', 'message': 'missing'},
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
        final from = body['from_id'] as int;
        final to = body['to_id'] as int;
        final inRange = [
          for (final id in ids)
            if (id >= from && id <= to) id,
        ];
        return {
          'messages': [
            for (final id in inRange)
              {
                'id': id,
                'chat_id': 1,
                'sender_id': 1,
                'created_at': 1583108356 + id,
                'updated_at': 1583108356 + id,
                'content': messages[id],
              },
          ],
          'has_older': ids.isNotEmpty && ids.first < from,
          'has_newer': ids.isNotEmpty && ids.last > to,
          'oldest_id': ids.isEmpty ? null : ids.first,
          'newest_id': ids.isEmpty ? null : ids.last,
          'requested_from': from,
          'requested_to': to,
        };
    }
    throw StateError('unexpected $name');
  }
}
