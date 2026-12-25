/// Which reactions there are, as each server answers it.
///
/// **Seam:** `AccountReactions.available` over the in-process server and over
/// the in-memory `BackendServer$Fake`. Who reacted and what is unread are the
/// packages' contracts, run beside each source.
library;

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_reactions.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_account.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_reactions_supabase.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:content_model/content_model.dart';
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
}
