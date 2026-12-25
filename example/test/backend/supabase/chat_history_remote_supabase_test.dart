import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_history.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/backend_transport_fake.dart';
import '../../support/test_history.dart';

void main() {
  group('ChatHistory over the backend', () {
    test('connect seeds newest boundary from load_chat last_message', () async {
      final source = await _connect((name, body) async {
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

    test('a chat the server does not have fails the connect', () async {
      expect(
        () => _connect((name, _) async {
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
          isA<BackendFailure$Refused>().having(
            (refused) => refused.slug,
            'slug',
            'chat_not_found',
          ),
        ),
      );
    });

    test('a chat whose answer has a field of another type is not reached: the '
        'copy kept serves it', () async {
      await expectLater(
        () => _connect(
          (_, _) async => {
            'chat': {'last_message': 'words'},
          },
        ),
        throwsA(isA<ChatHistoryUnreachable>()),
      );
    });

    test('fetchRange maps messages and updates boundaries', () async {
      final source = _source(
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
      final source = _source(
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
      expect((messages.last as ChatMessage$User).senderId, const UserId(2));
    });

    test('terminal oldest boundary sets reachedOldest', () async {
      final source = _source(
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
      final source = _source(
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
      'a range the server refuses throws the refusal with its slug',
      () async {
        final source = _source(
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
            isA<BackendFailure$Refused>().having(
              (refused) => refused.slug,
              'slug',
              'malformed_frame',
            ),
          ),
        );

        source.dispose();
      },
    );

    test('openingReadMark invokes get_read_state', () async {
      final source = _source(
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

      expect(await source.openingReadMark(), 9951);

      source.dispose();
    });

    test('openingReadMark returns null when no row', () async {
      final source = _source(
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

      expect(await source.openingReadMark(), isNull);

      source.dispose();
    });
  });
}

/// A chat connected over the functions [invoke] and [rpc] answer.
Future<ChatHistory> _connect(
  BackendAnswer<Map<String, dynamic>> invoke, {
  BackendAnswer<Object?>? rpc,
  SyncEngine? sync,
}) => TestHistory.connect(
  BackendTransport$Fake(invoke: invoke, rpc: rpc).client,
  sync: sync,
);

/// A chat over the functions [invoke] and [rpc] answer.
ChatHistory _source({
  BackendAnswer<Map<String, dynamic>>? invoke,
  BackendAnswer<Object?>? rpc,
}) => TestHistory.unopened(
  BackendTransport$Fake(invoke: invoke, rpc: rpc).client,
);
