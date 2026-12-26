/// The demo's peers reacting to a chat's messages.
///
/// **Seam:** `ReactionPeers` over the demo's update log; what the server
/// stores is what they did.
library;

import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/reaction_peers.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_account.dart';

const _chat = ChatId('c1');

void main() {
  late ChatServer$Fake server;
  late SyncSource$Fake log;
  late List<ReactionPeersTarget> recent;
  late ReactionPeers peers;
  final order = const AppReactionSet().order;

  setUp(() async {
    server = ChatServer$Fake(
      seed: TestAccount.of(shipped: 10, const [
        SeedChat(id: _chat, title: _chat, kind: ChatDeliveryKind.group),
      ]),
      peerDelay: Duration.zero,
    );
    log = await SyncSource$Fake.load(
      server: server,
      latency: Duration.zero,
      describe: BundledPacks.describe,
    );
    recent = [(id: 9, own: false), (id: 8, own: true), (id: 7, own: true)];
    peers = ReactionPeers(
      log: log,
      chatId: _chat,
      recent: () => recent,
      reactions: order,
    );
  });
  tearDown(() {
    peers.dispose();
    log.dispose();
    server.dispose();
  });

  Map<Reaction, int> on(int id) => {
    for (final ReactionCount(:reaction, :count)
        in server.reactionsOf(_chat, id)?.counts ?? const [])
      reaction: count,
  };

  test("a peer reacts to the user's newest message, unread, each time "
      'with another reaction', () {
    expect(peers.reactToOwn(), isTrue);
    expect(on(8), {order[0]: 1});
    expect(log.unreadReactionsOf(_chat), 1);

    peers.reactToOwn();
    expect(on(8), {order[1]: 1});

    recent = [(id: 9, own: false)];
    expect(peers.reactToOwn(), isFalse);
  });

  test("two peers react to the user's oldest recent message; reading one "
      'message leaves the others unread', () {
    peers
      ..reactToOwn()
      ..reactToOlder();
    expect(on(7).values, [2]);
    expect(log.unreadReactionsOf(_chat), 2);
    expect(server.oldestUnreadReactionIn(_chat), 7);

    server.seeReactions(_chat, {7});
    expect(log.unreadReactionsOf(_chat), 1);
    expect(server.oldestUnreadReactionIn(_chat), 8);
    server.seeReactions(_chat);
    expect(server.oldestUnreadReactionIn(_chat), isNull);
  });

  test('fills the newest message up to the limit of different reactions, '
      'and no further', () {
    peers
      ..fill(11)
      ..fill(11);
    expect(on(9), hasLength(11));
    peers.fill(12);
    expect(on(9), hasLength(12));
  });

  test('on their own: a chip appears, its count goes up and down, and '
      'another chip takes its place', () {
    peers.step();
    expect(on(9), {order[0]: 1});
    peers.step();
    expect(on(9), {order[0]: 2});
    peers.step();
    expect(on(9), {order[0]: 1, order[1]: 1});
    peers.step();
    expect(on(9), {order[1]: 1});
  });

  testWidgets('start plays a step at a time until stop; a second start '
      'changes nothing', (tester) async {
    peers
      ..start()
      ..start();
    expect(peers.running.value, isTrue);
    expect(on(9), {order[0]: 1});
    await tester.pump(peers.pace);
    expect(on(9), {order[0]: 2});

    peers.stop();
    await tester.pump(peers.pace * 5);
    expect(on(9), {order[0]: 2});
  });
}
