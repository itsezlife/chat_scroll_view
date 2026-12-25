import 'package:chat_scroll_view_example/src/backend/supabase/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BackendChatDataSource (Supabase)', () {
    test('connect seeds newest boundary from load_chat last_message', () async {
      final source = await BackendChatDataSource.connectForTest((
        name,
        body,
      ) async {
        expect(name, 'load_chat');
        expect(body['chat_id'], 1);
        return {
          'chat': {
            'id': 1,
            'kind': 1,
            'parent_id': null,
            'created_at': 1583108356,
            'updated_at': 1583108356,
            'title': 'Demo',
            'avatar_url': null,
            'last_message': {
              'id': 10004,
              'sender_id': 1,
              'created_at': 1583108356,
              'kind': 0,
              'flags': 0,
              'content_preview': 'hello',
            },
            'unread_count': 53,
            'member_count': 1,
          },
        };
      });

      expect(source.newestKnownId, 10004);
      expect(source.reachedNewest, isTrue);
      expect(source.reachedOldest, isFalse);

      source.dispose();
    });

    test('connect maps chat_not_found to seed hint', () async {
      expect(
        () => BackendChatDataSource.connectForTest((name, _) async {
          expect(name, 'load_chat');
          return {
            'error': {
              'code': 2000,
              'slug': 'chat_not_found',
              'message': 'missing',
              'retry_after_ms': 0,
              'extra': null,
            },
          };
        }),
        throwsA(
          isA<BackendConnectionException>().having(
            (e) => e.message,
            'message',
            contains('supabase db reset'),
          ),
        ),
      );
    });

    test('fetchRange maps messages and updates boundaries', () async {
      final source = BackendChatDataSource.forTest(
        invoke: (name, body) async {
          if (name == 'load_messages') {
            expect(body['from_id'], 65);
            expect(body['to_id'], 128);
            return {
              'messages': [
                {
                  'id': 65,
                  'chat_id': 1,
                  'sender_id': 1,
                  'created_at': 1583108356,
                  'updated_at': 1583108356,
                  'kind': 0,
                  'flags': 0,
                  'reply_to_id': null,
                  'content': 'hello',
                  'rich_content': null,
                  'extra': {'legacy_sender': 'alice'},
                },
              ],
              'has_more': false,
              'has_older': true,
              'has_newer': true,
              'oldest_id': 1,
              'newest_id': 10004,
              'requested_from': 65,
              'requested_to': 128,
            };
          }
          fail('unexpected $name');
        },
      )..seedBoundaries(newestKnownId: 10004, reachedNewest: true);

      final messages = await source.fetchRange(fromId: 65, toId: 128);

      expect(messages, hasLength(1));
      expect(messages.first.id, 65);
      expect(messages.first.sender, 'alice');
      expect(source.oldestKnownId, 65);
      expect(source.reachedOldest, isFalse);
      expect(source.reachedNewest, isTrue);

      source.dispose();
    });

    test('a message says who sent it: the server\'s user, and of a row filed '
        'under one user for many authors, only the demo user\'s own', () async {
      Map<String, Object?> row(int id, int sender, [String? author]) => {
        'id': id,
        'chat_id': 1,
        'sender_id': sender,
        'created_at': 1583108356,
        'updated_at': 1583108356,
        'kind': 0,
        'flags': 0,
        'reply_to_id': null,
        'content': 'x',
        'rich_content': null,
        'extra': {'legacy_sender': ?author},
      };
      final source = BackendChatDataSource.forTest(
        invoke: (name, _) async => {
          'messages': [
            row(1, 1, 'Hixie'),
            row(2, 1, 'alice'),
            row(3, 1),
            row(4, 2),
          ],
          'has_more': false,
          'has_older': false,
          'has_newer': false,
          'oldest_id': 1,
          'newest_id': 4,
          'requested_from': 1,
          'requested_to': 64,
        },
      );
      addTearDown(source.dispose);

      final messages = await source.fetchRange(fromId: 1, toId: 64);

      const me = UserId(1);
      expect(
        [for (final m in messages) m.isFrom(me)],
        [true, false, true, false],
      );
      expect([for (final m in messages) m.isFrom(null)], everyElement(isFalse));
      expect((messages.last as UserChatMessage).senderId, const UserId(2));
    });

    test('terminal oldest boundary sets reachedOldest', () async {
      final source = BackendChatDataSource.forTest(
        invoke: (name, _) async => {
          'messages': [
            {
              'id': 1,
              'chat_id': 1,
              'sender_id': 1,
              'created_at': 1583108356,
              'updated_at': 1583108356,
              'kind': 0,
              'flags': 0,
              'reply_to_id': null,
              'content': 'first',
              'rich_content': null,
              'extra': {'legacy_sender': 'bob'},
            },
          ],
          'has_more': false,
          'has_older': false,
          'has_newer': true,
          'oldest_id': 1,
          'newest_id': 10004,
          'requested_from': 1,
          'requested_to': 64,
        },
      )..seedBoundaries(newestKnownId: 10004, reachedNewest: true);

      await source.fetchRange(fromId: 1, toId: 64);

      expect(source.reachedOldest, isTrue);
      expect(source.oldestKnownId, 1);

      source.dispose();
    });

    test('fetchRange clamps chunk-0 fromId 0 to api from_id 1', () async {
      final source = BackendChatDataSource.forTest(
        invoke: (name, body) async {
          expect(name, 'load_messages');
          expect(body['from_id'], 1);
          expect(body['to_id'], 63);
          return {
            'messages': [
              {
                'id': 1,
                'chat_id': 1,
                'sender_id': 1,
                'created_at': 1583108356,
                'updated_at': 1583108356,
                'kind': 0,
                'flags': 0,
                'reply_to_id': null,
                'content': 'first',
                'rich_content': null,
                'extra': null,
              },
            ],
            'has_more': false,
            'has_older': false,
            'has_newer': true,
            'oldest_id': 1,
            'newest_id': 10004,
            'requested_from': 1,
            'requested_to': 63,
          };
        },
      );

      final messages = await source.fetchRange(fromId: 0, toId: 63);

      expect(messages, hasLength(1));
      expect(messages.first.id, 1);

      source.dispose();
    });

    test(
      'structured error throws BackendConnectionException with slug',
      () async {
        final source = BackendChatDataSource.forTest(
          invoke: (name, _) async => {
            'error': {
              'code': 9000,
              'slug': 'malformed_frame',
              'message': 'bad range',
              'retry_after_ms': 0,
              'extra': null,
            },
          },
        );

        expect(
          () => source.fetchRange(fromId: 10, toId: 5),
          throwsA(
            isA<BackendConnectionException>().having(
              (e) => e.message,
              'message',
              contains('malformed_frame'),
            ),
          ),
        );

        source.dispose();
      },
    );

    test('getLastReadMessageId invokes get_read_state', () async {
      final source = BackendChatDataSource.forTest(
        invoke: (name, body) async {
          expect(name, 'get_read_state');
          expect(body['chat_id'], 1);
          expect(body['user_id'], 1);
          return {
            'chat_id': 1,
            'user_id': 1,
            'last_read_message_id': 9951,
            'updated_at': 1710000000,
          };
        },
      );

      expect(await source.getLastReadMessageId(), 9951);

      source.dispose();
    });

    test('getLastReadMessageId returns null when no row', () async {
      final source = BackendChatDataSource.forTest(
        invoke: (name, _) async {
          expect(name, 'get_read_state');
          return {
            'chat_id': 1,
            'user_id': 1,
            'last_read_message_id': null,
            'updated_at': null,
          };
        },
      );

      expect(await source.getLastReadMessageId(), isNull);

      source.dispose();
    });

    test('markRead calls read_history as the signed-in user, with this '
        "client's write tag", () async {
      final transport = _RpcTransport();
      final source = BackendChatDataSource.forTest(
        writeTag: 'client-a',
        transport: transport,
        invoke: (name, _) async => fail('unexpected $name'),
      );

      expect(await source.markRead(10004), isA<BackendActionAnswer$Applied>());
      final (name, params) = transport.calls.single;
      expect(name, 'read_history');
      expect(params, {
        'p_chat_id': 1,
        'p_max_id': 10004,
        'p_write_tag': 'client-a',
      });

      source.dispose();
    });

    test('each client gets its own write tag', () {
      Future<Map<String, dynamic>> invoke(
        String name,
        Map<String, dynamic> body,
      ) async => fail('unexpected $name');
      final a = BackendChatDataSource.forTest(invoke: invoke);
      final b = BackendChatDataSource.forTest(invoke: invoke);

      expect(a.writeTag, isNotEmpty);
      expect(a.writeTag, isNot(b.writeTag));

      a.dispose();
      b.dispose();
    });

    group('account sync', () {
      const chat = CachedChatId('backend.1');
      late FakeSyncSource server;
      late SyncEngine engine;

      setUp(() async {
        server = FakeSyncSource();
        engine = SyncEngine(source: server, store: FakeSyncStore())..launched();
        await pumpEventQueue();
      });
      tearDown(() => engine.dispose());

      Future<({BackendChatDataSource source, List<String> heard})>
      open() async {
        final source = await BackendChatDataSource.connectForTest(
          (name, _) async => switch (name) {
            'load_chat' => {
              'chat': {
                'last_message': {'id': 10004},
              },
            },
            _ => fail('unexpected $name'),
          },
          transport: _RpcTransport(),
          sync: engine,
        );
        final heard = <String>[];
        source.readElsewhere.addListener(() => heard.add('read elsewhere'));
        source.historyStale.addListener(() => heard.add('stale'));
        return (source: source, heard: heard);
      }

      Future<void> commit(SyncUpdate update) async {
        server.append([update]);
        await pumpEventQueue();
      }

      test('a read mark above the ones this client sent is a read '
          'elsewhere', () async {
        final (:source, :heard) = await open();
        addTearDown(source.dispose);

        await commit(
          const SyncUpdate.readInbox(chat, maxId: 10004, stillUnread: 0),
        );

        expect(heard, ['read elsewhere']);
      });

      test("this client's own read mark coming back is not", () async {
        final (:source, :heard) = await open();
        addTearDown(source.dispose);
        await source.markRead(10004);

        await commit(
          const SyncUpdate.readInbox(chat, maxId: 10003, stillUnread: 1),
        );
        await commit(
          const SyncUpdate.readInbox(chat, maxId: 10004, stillUnread: 0),
        );

        expect(heard, isEmpty);
      });

      test('a history too long to list is stale', () async {
        final (:source, :heard) = await open();
        addTearDown(source.dispose);

        await commit(const SyncUpdate.chatTooLong(chat));

        expect(heard, ['stale']);
      });

      test("another chat's changes are not this chat's", () async {
        final (:source, :heard) = await open();
        addTearDown(source.dispose);

        await commit(
          const SyncUpdate.readInbox(
            CachedChatId('backend.2'),
            maxId: 9,
            stillUnread: 0,
          ),
        );

        expect(heard, isEmpty);
      });

      test('silent after dispose', () async {
        final (:source, :heard) = await open();
        source.dispose();

        await commit(
          const SyncUpdate.readInbox(chat, maxId: 10004, stillUnread: 0),
        );

        expect(heard, isEmpty);
      });
    });

    test('a read mark refused is a refusal with its slug; one not heard is '
        'unreachable', () async {
      final transport = _RpcTransport();
      final source = BackendChatDataSource.forTest(
        transport: transport,
        invoke: (name, _) async => fail('unexpected $name'),
      );

      transport.failure = const BackendRefused('forbidden');
      expect(
        await source.markRead(9999),
        isA<BackendActionAnswer$Refused>().having(
          (answer) => answer.slug,
          'slug',
          'forbidden',
        ),
      );
      transport.failure = const BackendUnreachable();
      expect(
        await source.markRead(9999),
        isA<BackendActionAnswer$Unreachable>(),
      );

      source.dispose();
    });

    Map<String, Object?> messageJson(
      String content, {
      String? clientMessageId,
    }) => {
      'id': 10005,
      'chat_id': 1,
      'sender_id': 1,
      'created_at': 1583108356,
      'updated_at': 1583108356,
      'kind': 0,
      'flags': 0,
      'reply_to_id': null,
      'content': content,
      'rich_content': null,
      'extra': {'legacy_sender': 'alice'},
      'client_message_id': ?clientMessageId,
    };

    test('deleteMessage names the message by its id or its client message '
        'id; a deleted answer is applied, a transient error unreachable, '
        'any other slug refused', () async {
      final calls = <Map<String, dynamic>>[];
      var answer = <String, dynamic>{'deleted': true};
      final source = BackendChatDataSource.forTest(
        invoke: (name, body) async {
          expect(name, 'delete_message');
          calls.add(body);
          return answer;
        },
      );

      expect(
        await source.deleteMessage(messageId: 7),
        isA<BackendActionAnswer$Applied>(),
      );
      expect(
        await source.deleteMessage(clientMessageId: 'cm1'),
        isA<BackendActionAnswer$Applied>(),
      );
      expect(calls[0]['message_id'], 7);
      expect(calls[0].containsKey('client_message_id'), isFalse);
      expect(calls[1]['client_message_id'], 'cm1');
      expect(calls[1].containsKey('message_id'), isFalse);

      answer = {
        'error': {
          'code': 503,
          'slug': 'service_unavailable',
          'message': 'busy',
          'retry_after_ms': 0,
          'extra': null,
        },
      };
      expect(
        await source.deleteMessage(messageId: 7),
        isA<BackendActionAnswer$Unreachable>(),
      );
      answer = {
        'error': {
          'code': 403,
          'slug': 'forbidden',
          'message': 'not yours',
          'retry_after_ms': 0,
          'extra': null,
        },
      };
      expect(
        await source.deleteMessage(messageId: 7),
        isA<BackendActionAnswer$Refused>().having(
          (refused) => refused.slug,
          'slug',
          'forbidden',
        ),
      );

      source.dispose();
    });

    test('publish sends the body and the client message id, answers the '
        'message as stored and inserts nothing', () async {
      const sent = '[a.com](https://a.com)  ';
      final source = BackendChatDataSource.forTest(
        invoke: (name, body) async {
          expect(name, 'send_message');
          expect(body['content'], sent, reason: 'sent as given, not rewritten');
          expect(body['client_message_id'], 'cm1');
          return {
            // What an ingest rule kept: trimmed, and one more link-class
            // entity than was sent.
            'message': messageJson(
              '[a.com](https://a.com) [@bob](username:bob)',
            ),
          };
        },
      )..seedBoundaries(newestKnownId: 10004, reachedNewest: true);

      final answer = await source.publish(
        content: sent,
        clientMessageId: 'cm1',
      );

      expect(
        answer,
        isA<BackendPublishAnswer$Accepted>().having(
          (accepted) => (accepted.message.id, accepted.message.content),
          'message',
          (10005, '[a.com](https://a.com) [@bob](username:bob)'),
        ),
      );
      expect(source.getMessage(10005), isNull, reason: "the outbox's to place");
      expect(source.newestKnownId, 10004);

      source.dispose();
    });

    test('a body the backend returns with no entity is detected once, as it '
        'is materialised', () async {
      final source = BackendChatDataSource.forTest(
        invoke: (name, body) async => {
          'message': messageJson('see https://example.com'),
        },
      );

      final answer = await source.publish(
        content: 'see https://example.com',
        clientMessageId: 'cm1',
      );

      expect(
        (answer as BackendPublishAnswer$Accepted).message.content,
        'see [https://example.com](https://example.com)',
      );

      source.dispose();
    });

    /// What publish answers for each failure: only a refusal the user must
    /// see is refused; everything that may pass is unreachable.
    final failures = <(String, Map<String, dynamic> Function(), Matcher)>[
      for (final slug in [
        'internal_error',
        'service_unavailable',
        'database_error',
      ])
        (
          'error slug $slug',
          () => {
            'error': {'code': 5000, 'slug': slug, 'message': 'down'},
          },
          isA<BackendPublishAnswer$Unreachable>().having(
            (a) => a.retryAfter,
            'retryAfter',
            isNull,
          ),
        ),
      (
        'error slug rate_limited with retry_after_ms',
        () => {
          'error': {
            'code': 3003,
            'slug': 'rate_limited',
            'message': 'slow down',
            'retry_after_ms': 4000,
          },
        },
        isA<BackendPublishAnswer$Unreachable>().having(
          (a) => a.retryAfter,
          'retryAfter',
          const Duration(seconds: 4),
        ),
      ),
      for (final slug in ['message_too_large', 'chat_not_found'])
        (
          'error slug $slug',
          () => {
            'error': {'code': 3001, 'slug': slug, 'message': 'no'},
          },
          isA<BackendPublishAnswer$Refused>().having(
            (a) => a.slug,
            'slug',
            slug,
          ),
        ),
      (
        'a timeout',
        () => throw BackendConnectionException('timed out', transient: true),
        isA<BackendPublishAnswer$Unreachable>(),
      ),
      (
        "the client's own transport error",
        () => throw const _SocketClosed(),
        isA<BackendPublishAnswer$Unreachable>(),
      ),
    ];
    for (final (name, answer, matcher) in failures) {
      test(
        'publish reads $name as ${matcher.describe(StringDescription())}',
        () async {
          final source = BackendChatDataSource.forTest(
            invoke: (_, _) async => answer(),
          )..seedBoundaries(newestKnownId: 10004, reachedNewest: true);

          expect(
            await source.publish(content: 'x', clientMessageId: 'cm1'),
            matcher,
          );
          expect(source.getMessage(10005), isNull);
          expect(source.newestKnownId, 10004);

          source.dispose();
        },
      );
    }
  });
}

/// A transport error of the client's own, as a closed socket throws.
final class _SocketClosed implements Exception {
  const _SocketClosed();
}

/// The calls [BackendChatDataSource.markRead] makes as the user, recorded;
/// [failure] thrown instead of answering when set.
final class _RpcTransport implements BackendTransport {
  final List<(String, Map<String, Object?>)> calls = [];
  Exception? failure;

  @override
  bool get signedIn => true;

  @override
  Future<void> signInAnonymously() async {}

  @override
  Future<bool> probe() async => true;

  @override
  Future<Object?> rpc(String function, Map<String, Object?> params) async {
    calls.add((function, params));
    if (failure case final failure?) throw failure;
    return const <String, Object?>{};
  }

  @override
  Future<Map<String, dynamic>> invoke(
    String function,
    Map<String, Object?> body,
  ) => fail('unexpected $function');

  @override
  void Function() followInserts({
    required String table,
    required String column,
    required Object value,
    required void Function(Map<String, dynamic> row) onInsert,
    required void Function({required bool up}) onLink,
  }) => fail('unexpected follow of $table');

  @override
  void Function() followBroadcast({
    required String topic,
    required void Function(String event, Map<String, dynamic> payload) onEvent,
    required void Function({required bool up}) onLink,
  }) => fail('unexpected follow of $topic');
}
