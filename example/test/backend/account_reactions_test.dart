/// Which reactions there are, as each server answers it.
///
/// **Seam:** `AccountReactions.available` over the in-process server and over
/// the in-memory `BackendServer$Fake`. Who reacted and what is unread are the
/// packages' contracts, run beside each source.
library;

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_reactions.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_reactions_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/available_reactions_controller.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/available_reactions_setting.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/backend_server_fake.dart';
import '../support/test_account.dart';

/// A Supabase project with [reactions], and what the app asks of it.
({BackendServer$Fake server, AccountReactions reactions}) _supabaseOf(
  List<Reaction> reactions,
) {
  final server = BackendServer$Fake()..library.reactions = reactions;
  return (
    server: server,
    reactions: AccountReactions$Supabase(
      server.client,
      session: BackendSession(
        client: server.client,
        store: FakeKeyValueStore(),
      ),
    ),
  );
}

void main() {
  AccountReactions fakeOf(AccountSeed seed) {
    final server = ChatServer$Fake(seed: seed);
    addTearDown(server.dispose);
    return AccountReactions$Fake(server);
  }

  const heart = Reaction.emoji('❤️');
  const thumb = Reaction.emoji('👍');

  for (final (name, make, expected) in [
    (
      'the in-process server answers its own, in its order',
      () => fakeOf(
        AccountSeed(
          self: TestAccount.me,
          reactions: AvailableReactions(const [heart, thumb]),
        ),
      ),
      [heart, thumb],
    ),
    (
      'an in-process server without any answers none',
      () => fakeOf(TestAccount.seed),
      <Reaction>[],
    ),
    (
      'a Supabase project answers its own, in its order',
      () => _supabaseOf([heart, thumb]).reactions,
      [heart, thumb],
    ),
    (
      'a Supabase project not seeded answers none',
      () => _supabaseOf(const []).reactions,
      <Reaction>[],
    ),
  ]) {
    test(name, () async {
      final server = make();
      final answer = await server.available();
      expect(answer.order, expected);
      expect(await server.available(), answer, reason: 'asked again');
    });
  }

  test('the bundled account has its reactions, the thumb first', () async {
    final answer = await fakeOf(BundledAccount.seed()).available();
    expect(answer.order.first, thumb);
    expect(answer.order.length, greaterThan(60));
  });

  group('the in-process server answers a request:', () {
    // The reactions of a server [latency] away.
    void run(
      void Function(
        FakeAsync async,
        AccountReactions reactions,
        ChatServerRequests requests,
      )
      body,
    ) => fakeAsync((async) {
      final server = ChatServer$Fake(
        seed: AccountSeed(
          self: TestAccount.me,
          reactions: AvailableReactions(const [heart]),
        ),
      );
      server.requests
        ..latency = const Duration(hours: 1)
        ..latencies[ChatServerRequest.availableReactions] = const Duration(
          milliseconds: 300,
        );
      body(async, AccountReactions$Fake(server), server.requests);
      server.dispose();
    });

    Object? ended;
    void ask(AccountReactions reactions) {
      ended = null;
      reactions.available().then<void>(
        (answer) => ended = answer,
        onError: (Object error) => ended = error,
      );
    }

    test('after its latency', () {
      run((async, reactions, _) {
        ask(reactions);
        async.elapse(const Duration(milliseconds: 299));
        expect(ended, isNull);
        async.elapse(const Duration(milliseconds: 1));
        expect(ended, AvailableReactions(const [heart]));
      });
    });

    test('not at all with the network cut, before or under way', () {
      run((async, reactions, requests) {
        ask(reactions);
        async.elapse(const Duration(milliseconds: 100));
        requests.isCut = () => true;
        async.elapse(const Duration(seconds: 1));
        expect(ended, isA<ReactionsUnreachable>());
        ask(reactions);
        async.flushMicrotasks();
        expect(ended, isA<ReactionsUnreachable>());
      });
    });

    test('with a refusal of its own, until it is lifted', () {
      run((async, reactions, requests) {
        requests.refusals
          ..[ChatServerRequest.chatFacts] = 'another'
          ..[ChatServerRequest.availableReactions] = 'not_now';
        ask(reactions);
        async.elapse(const Duration(seconds: 1));
        expect(
          ended,
          isA<ChatServerRefused>().having((e) => e.code, 'code', 'not_now'),
        );
        requests.refusals.remove(ChatServerRequest.availableReactions);
        ask(reactions);
        async.elapse(const Duration(seconds: 1));
        expect(ended, AvailableReactions(const [heart]));
      });
    });
  });

  group('a Supabase project answers a request:', () {
    test(
      'after its latency, and not at all when the network is cut under way',
      () {
        fakeAsync((async) {
          final (:server, :reactions) = _supabaseOf([heart]);
          server.library.latency = const Duration(seconds: 1);
          Object? ended;
          void ask() {
            ended = null;
            reactions.available().then<void>(
              (answer) => ended = answer,
              onError: (Object error) => ended = error,
            );
          }

          ask();
          async.elapse(const Duration(milliseconds: 999));
          expect(ended, isNull);
          async.elapse(const Duration(milliseconds: 1));
          expect(ended, AvailableReactions(const [heart]));

          ask();
          async.elapse(const Duration(milliseconds: 500));
          server.reachable = false;
          async.elapse(const Duration(milliseconds: 500));
          expect(ended, isA<ReactionsUnreachable>());
        });
      },
    );

    test('as a refusal of its own', () async {
      final (:server, :reactions) = _supabaseOf([heart]);
      server.refuse['get_available_reactions'] = 'forbidden';
      await expectLater(
        reactions.available(),
        throwsA(
          isA<BackendFailure$Refused>().having(
            (refused) => refused.slug,
            'slug',
            'forbidden',
          ),
        ),
      );
    });

    test('and one without the migration leaves the last answer on the device, '
        'to be asked again as the connection is back', () async {
      final (:server, :reactions) = _supabaseOf([heart, thumb]);
      server.library.deployed = false;
      final kept = await AvailableReactionsSetting.declaration.load(
        FakeKeyValueStore(),
      );
      await kept.set(AvailableReactions(const [heart]));
      final connection = ValueNotifier(ConnectionStatus.online);
      final controller = AvailableReactionsController(
        kept: kept,
        server: reactions,
        connection: connection,
      );
      addTearDown(() {
        controller.dispose();
        kept.dispose();
        connection.dispose();
      });

      await controller.refresh();
      expect(controller.state.error, isA<ReactionsUnreachable>());
      expect(controller.available.value.order, [heart]);

      server.library.deployed = true;
      connection
        ..value = ConnectionStatus.connecting
        ..value = ConnectionStatus.online;
      await pumpEventQueue();
      expect(controller.available.value.order, [heart, thumb]);
    });
  });
}
