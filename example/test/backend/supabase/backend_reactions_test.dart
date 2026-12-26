/// Message reactions against the demo backend: what each action calls, each
/// refusal as the denial it is, and the two lists read from the server.
///
/// **Seam:** the action sender of `AccountMessages$Supabase` and
/// `AccountReactions$Supabase` over `BackendServer$Fake`; the refusal
/// codes over `BackendTransport$Supabase` with an HTTP client that answers
/// as PostgREST does.
library;

import 'dart:convert';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/reaction_refusal.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_commands_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_messages_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_reactions_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_reactions_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport_supabase.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../../support/backend_server_fake.dart';
import '../../support/test_account.dart';

const _chat = ChatId('backend.1');
const _thumb = Reaction.emoji('\u{1F44D}');
const _custom = Reaction.custom(ContentKey.document('77'));

Future<BackendServer$Fake> _signedIn() async {
  final server = BackendServer$Fake();
  await server.signInAnonymously();
  await server.rpc('join_demo', {'p_as_user': 1});
  server.calls.clear();
  return server;
}

ChatActionSender _senderOver(BackendTransport transport) {
  final client = BackendClient(transport);
  return AccountMessages$Supabase(
    client,
    session: TestAccount.session,
    commands: AccountCommands$Supabase(client),
  ).actions;
}

Future<ChatActionAnswer> _sent(ChatActionSender sender, ChatAction action) =>
    sender.send(
      ChatActionRequest(
        chatId: _chat,
        id: const ActionId('a-1'),
        action: action,
      ),
    );

AccountReactions _reactionsOf(BackendServer$Fake server) =>
    AccountReactions$Supabase(
      server.client,
      session: BackendSession(
        client: server.client,
        store: FakeKeyValueStore(),
      ),
    );

void main() {
  group('the actions', () {
    late BackendServer$Fake server;
    late ChatActionSender sender;

    setUp(() async {
      server = await _signedIn();
      sender = _senderOver(server);
    });

    final cases = <String, (ChatAction, (String, Map<String, Object?>))>{
      'reactions on a message the server numbered': (
        ChatAction.reactions(const EditTarget.sent(41), const [
          _thumb,
          _custom,
        ]),
        (
          'set_message_reactions',
          {
            'p_chat_id': 1,
            'p_reactions': ['unicode:1F44D', 'document:77'],
            'p_message_id': 41,
          },
        ),
      ),
      'reactions on the own message by its client id, taken off': (
        ChatAction.reactions(
          const EditTarget.outgoing(ClientMessageId('c-1')),
          const [],
        ),
        (
          'set_message_reactions',
          {
            'p_chat_id': 1,
            'p_reactions': <String>[],
            'p_client_message_id': 'c-1',
          },
        ),
      ),
      'reactions read': (
        ChatAction.readReactions(const {9, 4}),
        (
          'read_reactions',
          {
            'p_chat_id': 1,
            'p_message_ids': [4, 9],
          },
        ),
      ),
      'every reaction read': (
        const ChatAction.readAllReactions(),
        ('read_all_reactions', {'p_chat_id': 1}),
      ),
    };
    for (final MapEntry(key: name, value: (action, call)) in cases.entries) {
      test(name, () async {
        expect(await _sent(sender, action), const ChatActionAnswer.applied());
        expect(server.calls, hasLength(1));
        expect(server.calls.single.$1, call.$1);
        expect(server.calls.single.$2, call.$2);
      });
    }

    test('a server not reached leaves the action pending', () async {
      server.reachable = false;

      expect(
        await _sent(sender, const ChatAction.readAllReactions()),
        isA<ChatActionAnswer$Unreachable>(),
      );
    });
  });

  group('a refusal, from the database to its denial', () {
    // As PostgREST answers an exception a function raised.
    BackendTransport refusing(String code, String message) {
      final client = SupabaseClient(
        'http://backend.invalid',
        'key',
        httpClient: MockClient(
          (request) async => http.Response(
            jsonEncode({
              'code': code,
              'message': message,
              'details': null,
              'hint': null,
            }),
            400,
            headers: {'content-type': 'application/json'},
            request: request,
          ),
        ),
      );
      addTearDown(client.dispose);
      return BackendTransport$Supabase(
        client,
        health: Uri.parse('http://backend.invalid/health'),
        apiKey: 'key',
      );
    }

    final react = ChatAction.reactions(const EditTarget.sent(41), const [
      _thumb,
    ]);
    const refusals = <(String, String, ReactionDenial?)>[
      ('RX001', 'reactions_off', ReactionDenial.off),
      ('RX001', 'reaction_not_allowed', ReactionDenial.notAllowed),
      ('RX001', 'reaction_not_in_list', ReactionDenial.notInChatList),
      (
        'RX001',
        'custom_reaction_unavailable',
        ReactionDenial.customUnavailable,
      ),
      ('RX001', 'reaction_limit', ReactionDenial.distinctLimit),
      ('42501', 'not_chat_member', null),
      ('P0002', 'message_not_found', null),
    ];
    for (final (code, message, denial) in refusals) {
      test('$code $message', () async {
        final sender = _senderOver(refusing(code, message));

        final answer = await _sent(sender, react);

        expect(
          answer,
          isA<ChatActionAnswer$Rejected>().having(
            (rejected) => ReactionRefusal.denialOf(rejected.code),
            'denial',
            denial,
          ),
        );
      });
    }

    test('a failure of the server is no refusal', () async {
      final sender = _senderOver(refusing('40P01', 'deadlock'));

      expect(await _sent(sender, react), isA<ChatActionAnswer$Unreachable>());
    });
  });

  group(r'AccountReactions$Supabase.reactors', () {
    final at = DateTime.utc(2026, 12, 8, 10);
    final reactors = [
      Reactor(
        user: const UserId(3),
        reaction: _thumb,
        date: at.add(const Duration(minutes: 2)),
        unread: true,
      ),
      Reactor(
        user: const UserId(2),
        reaction: _custom,
        date: at.add(const Duration(minutes: 1)),
      ),
      Reactor(user: const UserId(1), reaction: _thumb, date: at, mine: true),
    ];

    Future<BackendServer$Fake> serverWithReactors() async =>
        (await _signedIn())
          ..reactors[(1, 41)] = [
            for (final reactor in reactors)
              {
                'user_id': reactor.user.value,
                'reaction': BackendReactionsAdapter.textOf(reactor.reaction),
                'date': reactor.date.millisecondsSinceEpoch ~/ 1000,
                'unread': reactor.unread,
                'mine': reactor.mine,
              },
          ];

    ReactorsSourceContract.run(
      () async => ReactorsSourceHarness(
        source: _reactionsOf(await serverWithReactors()).reactors,
        chat: _chat,
        message: 41,
        reactors: reactors,
        unreadable: 42,
      ),
    );

    test('a server not reached is unreachable; a refusal is not', () async {
      final server = await serverWithReactors();
      final source = _reactionsOf(server).reactors;

      server.reachable = false;
      await expectLater(
        source.page(_chat, 41, limit: 10),
        throwsA(isA<ReactionsUnreachable>()),
      );

      server
        ..reachable = true
        ..refuse['get_message_reactors'] = 'forbidden';
      await expectLater(
        source.page(_chat, 41, limit: 10),
        throwsA(isA<BackendFailure$Refused>()),
      );
    });

    test('asks for no more than the server gives at once', () async {
      final server = await serverWithReactors();
      await _reactionsOf(server).reactors.page(_chat, 41, limit: 500);

      expect(server.calls.single.$2['p_limit'], 100);
    });
  });

  group(r'AccountReactions$Supabase.unread', () {
    UnreadReactionsSourceContract.run(
      () async => UnreadReactionsSourceHarness(
        source: _reactionsOf(
          (await _signedIn())..oldestUnreadReaction[1] = 7,
        ).unread,
        chat: _chat,
        oldest: 7,
        readChat: const CachedChatId('backend.2'),
      ),
    );

    test('a server not reached is unreachable', () async {
      final server = await _signedIn();
      server.reachable = false;

      await expectLater(
        _reactionsOf(server).unread.oldest(_chat),
        throwsA(isA<ReactionsUnreachable>()),
      );
    });
  });

  group(r'AccountReactions$Supabase.rightsIn', () {
    Future<ReactionCapabilities> read(Map<String, dynamic>? rules) async {
      final server = await _signedIn();
      if (rules != null) server.reactionRules[1] = rules;
      return _reactionsOf(server).rightsIn(_chat)!;
    }

    test('a chat that set nothing allows everything', () async {
      expect(await read(null), const ReactionCapabilities());
    });

    test('a list, the limits and what the user may not do', () async {
      expect(
        await read({
          'mode': 'list',
          'list': ['unicode:1F44D', 'later:1', 'document:77'],
          'own_limit': 3,
          'distinct_limit': 5,
          'custom': false,
          'can_react': false,
        }),
        ReactionCapabilities(
          reactionsMode: ReactionsMode.list(const [_thumb, _custom]),
          ownReactionsMax: 3,
          distinctReactionsMax: 5,
          customReactions: const Capability.denied(
            DenialReason.reaction(ReactionDenial.customUnavailable),
          ),
          canReact: const Capability.denied(
            DenialReason.reaction(ReactionDenial.notAllowed),
          ),
        ),
      );
    });

    test('off, and a mode of a later server', () async {
      Map<String, dynamic> rules(String mode) => {
        'mode': mode,
        'list': const <Object?>[],
        'own_limit': 1,
        'distinct_limit': 11,
        'custom': true,
        'can_react': true,
      };
      expect(
        (await read(rules('none'))).reactionsMode,
        const ReactionsMode.none(),
      );
      expect(
        (await read(rules('some'))).reactionsMode,
        const ReactionsMode.all(),
      );
    });

    test('a server not reached is unreachable', () async {
      final server = await _signedIn();
      server.reachable = false;
      await expectLater(
        _reactionsOf(server).rightsIn(_chat)!,
        throwsA(isA<ReactionsUnreachable>()),
      );
    });
  });
}
