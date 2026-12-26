/// The demo's reactions end to end, without a screen: a choice shows at
/// once, waits out a cut, outlives a restart and goes back when the server
/// refuses it; a burst is sent once, as its last set; a peer's reaction
/// reaches the open chat through account sync.
///
/// **Seam:** `OutboxChat.reactions` of a generated chat, over
/// `FakeOutboxTransfers`, one `ChatServer$Fake` and, where a peer reacts,
/// `AccountSync` over the demo's update log.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:flutter_test/flutter_test.dart';
import 'package:listen/listen.dart' as listen;
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

const _chat = ChatId('c1');
const _history = 20;
const _message = 5;
const _thumb = Reaction.emoji('👍');
const _heart = Reaction.emoji('❤️');
const _peer = UserId(SeedPerson.firstId);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeOutboxTransfers transfers;
  late ChatServer$Fake server;
  late foundation.ValueNotifier<bool> cut;

  setUp(() {
    transfers = FakeOutboxTransfers();
    server = ChatServer$Fake(
      seed: TestAccount.of(shipped: _history, const [
        SeedChat(id: _chat, title: _chat, kind: ChatDeliveryKind.group),
      ]),
      peerDelay: Duration.zero,
    );
    cut = foundation.ValueNotifier(false);
  });

  AppOutbox outboxOver() =>
      TestOutbox.over(transfers, server: server, networkCut: cut);

  Iterable<PublishJobSnapshot> jobs() =>
      transfers.jobs.where((job) => job.publisher == ChatActions.publisherId);

  void networkBack() {
    cut.value = false;
    for (final job in jobs().toList()) {
      if (job.state is PublishJobState$Completed) continue;
      transfers.setState(job.id, const PublishJobState.publishing());
    }
  }

  Map<Reaction, int> countsAt(OutboxChat chat, [int id = _message]) => {
    for (final ReactionCount(:reaction, :count)
        in chat.reactions.effectiveAt(id).counts)
      reaction: count,
  };

  List<Reaction> ownAt(OutboxChat chat) =>
      chat.reactions.effectiveAt(_message).own;

  // The shipped rows in the source, as the viewport's fetch leaves them.
  Future<GeneratedChatDataSource> loaded() async {
    final source = GeneratedChatDataSource(messageCount: _history);
    source.upsertMessages(
      await source.fetchRange(fromId: 0, toId: _history - 1),
    );
    return source;
  }

  group('without account sync', () {
    late AppOutbox demo;
    late OutboxChat chat;
    final denied = <DenialReason>[];

    Future<void> open({
      ReactionCapabilities reactions = const ReactionCapabilities(),
    }) async {
      denied.clear();
      demo = outboxOver();
      chat = demo.chat(_chat);
      chat.bind(await loaded())
        ..followCapabilities(
          listen.ValueNotifier(ChatCapabilities(reactions: reactions)),
        )
        ..addDeniedListener((_, reason) => denied.add(reason));
      await chat.restore();
    }

    test('a choice shows at once and stays once the server took it', () async {
      await open();
      addTearDown(demo.dispose);
      var told = 0;
      chat.reactions.changes.addListener(() => told++);

      chat.reactions.react(_message, _heart, ReactionTrigger.pick);
      expect(countsAt(chat), {_heart: 1});
      expect(ownAt(chat), [_heart]);
      expect(told, 1);
      expect(server.reactionsOf(_chat, _message), isNull);

      final seen = <Map<Reaction, int>>[];
      chat.reactions.changes.addListener(() => seen.add(countsAt(chat)));
      await pumpEventQueue();
      expect(server.reactionsOf(_chat, _message)!.own, [_heart]);
      expect(ownAt(chat), [_heart]);
      expect(seen, everyElement({_heart: 1}), reason: 'the chip never blinks');
    });

    test("the reactor's date does not move between two reads", () async {
      await open();
      addTearDown(demo.dispose);
      cut.value = true;
      chat.reactions.react(_message, _heart, ReactionTrigger.pick);

      final first = chat.reactions.effectiveAt(_message);
      await Future<void>.delayed(const Duration(milliseconds: 2));
      expect(chat.reactions.effectiveAt(_message), first);
    });

    test('a second reaction takes the first one\'s place at the default '
        'limit; pressing it again takes it off', () async {
      await open();
      addTearDown(demo.dispose);

      chat.reactions.react(_message, _heart, ReactionTrigger.pick);
      chat.reactions.react(_message, _thumb, ReactionTrigger.pick);
      expect(countsAt(chat), {_thumb: 1});

      chat.reactions.react(_message, _thumb, ReactionTrigger.chip);
      expect(countsAt(chat), isEmpty);
      await pumpEventQueue();
      expect(server.reactionsOf(_chat, _message), isNull);
    });

    test('a pending choice waits out a cut and survives a restart', () async {
      await open();
      cut.value = true;
      chat.reactions.react(_message, _heart, ReactionTrigger.pick);
      await pumpEventQueue();
      await demo.dispose();
      expect(server.reactionsOf(_chat, _message), isNull);

      await open();
      addTearDown(demo.dispose);
      expect(countsAt(chat), {_heart: 1});

      networkBack();
      await pumpEventQueue();
      expect(server.reactionsOf(_chat, _message)!.own, [_heart]);
      expect(countsAt(chat), {_heart: 1});
    });

    test('a refused choice goes back to the server\'s reactions and says '
        'why', () async {
      await open();
      addTearDown(demo.dispose);
      server.script(_chat, ChatServerScript.rejectReaction);

      chat.reactions.react(_message, _heart, ReactionTrigger.pick);
      expect(countsAt(chat), {_heart: 1});
      await pumpEventQueue();
      expect(countsAt(chat), isEmpty);
      expect(denied, [const DenialReason.reaction(ReactionDenial.notAllowed)]);

      chat.reactions.react(_message, _heart, ReactionTrigger.pick);
      await pumpEventQueue();
      expect(countsAt(chat), {_heart: 1}, reason: 'the next one is taken');
    });

    test('a burst on a chip is sent once, as its last set', () async {
      await open();
      addTearDown(demo.dispose);
      server.react(_chat, _message, user: _peer, reactions: const [_heart]);
      cut.value = true;
      for (var i = 0; i < 5; i++) {
        chat.reactions.react(_message, _heart, ReactionTrigger.pick);
      }
      await pumpEventQueue();
      expect(ownAt(chat), [_heart]);

      var sets = 0;
      final heard = server.changes.listen((_) => sets++);
      addTearDown(heard.cancel);
      networkBack();
      await pumpEventQueue();
      expect(sets, 1);
      expect(server.reactionsOf(_chat, _message)!.countOf(_heart)!.count, 2);
    });

    test('a denied choice puts nothing in the log', () async {
      await open(
        reactions: const ReactionCapabilities(
          reactionsMode: ReactionsMode.none(),
        ),
      );
      addTearDown(demo.dispose);

      expect(
        chat.reactions.react(_message, _heart, ReactionTrigger.pick),
        const ReactionTapResult.denied(ReactionDenial.off),
      );
      expect(denied, [const DenialReason.reaction(ReactionDenial.off)]);
      expect(jobs(), isEmpty);
    });

    test('a message not sent yet takes no reaction', () async {
      await open();
      addTearDown(demo.dispose);
      cut.value = true;
      chat.sendText('mine');

      expect(
        chat.reactions.react(_history, _heart, ReactionTrigger.pick),
        const ReactionTapResult.unchanged(),
      );
    });

    test("an edit keeps the message's reactions", () async {
      await open();
      addTearDown(demo.dispose);
      chat.reactions.react(_message, _heart, ReactionTrigger.pick);
      await pumpEventQueue();

      chat.binding.edit(_message, const MessageEdit(body: 'another text'));
      await pumpEventQueue();
      expect(countsAt(chat), {_heart: 1});
    });
  });

  group('with account sync', () {
    late AppOutbox demo;
    late OutboxChat chat;
    late SyncSource$Fake log;
    late AccountSync sync;

    setUp(() async {
      demo = outboxOver();
      log = await SyncSource$Fake.load(
        server: server,
        latency: Duration.zero,
        describe: BundledPacks.describe,
      );
      sync = AccountSync(
        source: log,
        store: FakeSyncStore(),
        outbox: demo.outbox,
      );
      demo.followSync(sync.engine, sync.receipts);
      sync.start();
      chat = demo.chat(_chat);
      chat.bind(await loaded());
      await chat.restore();
      await pumpEventQueue();
    });

    tearDown(() async {
      sync.dispose();
      log.dispose();
      await demo.dispose();
    });

    test("a peer's reaction appears, its count changes and it goes", () async {
      log.peerReacts(_chat, _message, peer: _peer, reactions: const [_heart]);
      await pumpEventQueue();
      expect(countsAt(chat), {_heart: 1});

      const other = UserId(SeedPerson.firstId + 1);
      log.peerReacts(_chat, _message, peer: other, reactions: const [_heart]);
      await pumpEventQueue();
      expect(countsAt(chat), {_heart: 2});

      chat.reactions.react(_message, _heart, ReactionTrigger.chip);
      expect(countsAt(chat), {_heart: 3});

      log
        ..peerReacts(_chat, _message, peer: _peer, reactions: const [])
        ..peerReacts(_chat, _message, peer: other, reactions: const []);
      await pumpEventQueue();
      expect(countsAt(chat), {_heart: 1});
      expect(ownAt(chat), [_heart]);
    });

    test('a shipped message read after the reaction shows it', () async {
      final source = GeneratedChatDataSource(messageCount: _history);
      const lateChat = ChatId('late');
      final late = demo.chat(lateChat);
      server.open(lateChat, nextId: _history);
      server.react(lateChat, 2, user: _peer, reactions: const [_heart]);
      late.bind(source);
      await late.restore();
      expect(countsAt(late, 2), isEmpty);

      source.upsertMessages(
        await source.fetchRange(fromId: 0, toId: _history - 1),
      );
      await pumpEventQueue();
      expect(countsAt(late, 2), {_heart: 1});
    });

    test("a reaction to the user's own message is unread until seen", () async {
      int unread() => sync.chatList.value.single.unreadReactions;

      chat.sendText('mine');
      await pumpEventQueue();
      log.peerReacts(
        _chat,
        chat.binding.serverIdOf(_history),
        peer: _peer,
        reactions: const [_heart],
        toUser: true,
      );
      await pumpEventQueue();
      expect(countsAt(chat, _history), {_heart: 1});
      expect(unread(), 1);

      log.readReactions(_chat);
      await pumpEventQueue();
      expect(unread(), 0);
      expect(countsAt(chat, _history), {_heart: 1});
    });
  });
}
