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
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/backend_server_fake.dart';
import '../support/test_account.dart';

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
    // Its schema has the rules of each chat and no list of the account's.
    (
      'Supabase names none',
      () => AccountReactions$Supabase(BackendServer$Fake().client),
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
}
