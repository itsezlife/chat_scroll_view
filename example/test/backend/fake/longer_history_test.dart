/// A build that ships chats with a longer history than the build that ran
/// before it: what was sent into the chats by then stays, after the longer
/// history, and every message of a chat has a number of its own.
///
/// **Seam:** the app's dependencies twice over one key-value store and one
/// database folder, the second time over a seed with more messages; each chat
/// opened by the app's `ChatRepository`.
library;

import 'dart:io';

import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/fake/chat_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_account.dart';
import '../../support/test_dependencies.dart';

const _chat = ChatId('review');
const _thumb = Reaction.emoji('👍');

/// How many messages the chats started with in the build before, and in this
/// one: the voices, the music and the round videos came after.
final int _before = _messages.length - 8;
final int _now = _messages.length;

final List<IChatMessage> _messages = [
  for (final (id, message) in SeedMediaMessages.all.indexed)
    message.toMessage(
      id: id,
      sender: TestAccount.alice,
      time: DateTime.utc(2026, 12, 11),
    ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeKeyValueStore storage;
  late Directory folder;

  setUp(() {
    storage = FakeKeyValueStore();
    folder = Directory.systemTemp.createTempSync('longer_history');
  });
  tearDown(() => folder.deleteSync(recursive: true));

  // One run of a build whose chats start with [count] messages.
  Future<Dependencies> launch(int count) async {
    final dependencies = await createTestDependencies(
      storage: storage,
      databaseDirectory: () async => folder.path,
      accountSync: true,
      outboxTransfers: FakeOutboxTransfers(),
      seed: TestAccount.of(
        [
          SeedChat(
            id: _chat,
            title: 'Review',
            kind: ChatDeliveryKind.group,
            actors: [TestAccount.alice.id],
          ),
        ],
        people: const [TestAccount.alice],
        histories: TestHistories.all(_Shipped(_messages.take(count).toList())),
      ),
    );
    await pumpEventQueue(times: 50);
    return dependencies;
  }

  Future<OpenedChat> open(Dependencies app, ChatId chat) async {
    final opened = await app.account.chats.open(
      chat,
      kind: ChatDeliveryKind.group,
    );
    final source = opened.source;
    await source.fetchRange(fromId: 0, toId: 63).then(source.upsertMessages);
    await pumpEventQueue(times: 50);
    return opened;
  }

  // The rows of [chat], oldest first.
  List<ChatMessage$User> rowsOf(OpenedChat chat) => [
    for (var id = 0; id <= (chat.source.newestKnownId ?? -1); id++)
      if (chat.source.getMessage(id) case final ChatMessage$User row) row,
  ];

  Iterable<ChatMessage$User> soundsOf(OpenedChat chat) => rowsOf(chat).where(
    (row) => row.media.any(
      (item) => switch (item.kind) {
        MediaItemKind.voice ||
        MediaItemKind.round ||
        MediaItemKind.audio => item.lifetime == MediaLifetime.none,
        _ => false,
      },
    ),
  );

  // A reaction goes on each voice, round video and piece of music, and each
  // still has it once the server answered.
  Future<void> expectReactionsStay(OpenedChat opened) async {
    final sounds = [...soundsOf(opened)];
    expect(sounds, hasLength(7));
    final reactions = opened.outbox.reactions;
    for (final ChatMessage$User(:id) in sounds) {
      reactions.react(id, _thumb, ReactionTrigger.quick);
      expect(reactions.effectiveAt(id).own, [_thumb]);
    }
    await pumpEventQueue(times: 200);
    expect(
      [
        for (final ChatMessage$User(:id) in sounds)
          if (!reactions.effectiveAt(id).own.contains(_thumb)) id,
      ],
      isEmpty,
      reason: 'the messages that lost it',
    );
  }

  // The build before runs, [posted] messages come into [_chat], and it ends.
  Future<void> runBefore({required int posted}) async {
    final app = await launch(_before);
    await open(app, _chat);
    for (var n = 1; n <= posted; n++) {
      app.serverLog.postPeer(_chat, body: 'Posted $n');
    }
    await pumpEventQueue(times: 50);
    app.dispose();
    await pumpEventQueue(times: 50);
  }

  test('a reaction on a voice, a round video and music stays in a chat no '
      'message came into before', () async {
    await runBefore(posted: 0);
    final app = await launch(_now);
    addTearDown(app.dispose);
    await expectReactionsStay(await open(app, _chat));
  });

  test('a reaction on them stays in a chat messages came into before, and '
      'the messages come after them', () async {
    await runBefore(posted: 4);
    final app = await launch(_now);
    addTearDown(app.dispose);
    final opened = await open(app, _chat);
    await expectReactionsStay(opened);

    final rows = rowsOf(opened);
    expect(
      [for (final row in rows) row.id],
      [for (var id = 0; id < _now + 4; id++) id],
    );
    expect(
      [for (final row in rows.skip(_now)) row.content],
      ['Posted 1', 'Posted 2', 'Posted 3', 'Posted 4'],
    );
    expect([
      for (final row in rows.skip(_now))
        ...opened.outbox.reactions.effectiveAt(row.id).own,
    ], isEmpty);
  });

  test('a device that already ran this build over the shared numbers is put '
      'right too', () async {
    await runBefore(posted: 4);
    // Where it had put the messages: after the longer history, by the numbers
    // the voices have too.
    await LocalIdStore(
      storage,
    ).write(_chat, {for (var n = 0; n < 4; n++) _before + n: _now + n});
    final app = await launch(_now);
    addTearDown(app.dispose);
    final opened = await open(app, _chat);
    await expectReactionsStay(opened);
    expect(
      [for (final row in rowsOf(opened).skip(_now)) row.content],
      ['Posted 1', 'Posted 2', 'Posted 3', 'Posted 4'],
    );
  });

  test('the reactions are there at the next launch, and nothing moves '
      'again', () async {
    await runBefore(posted: 4);
    final second = await launch(_now);
    await expectReactionsStay(await open(second, _chat));
    second.dispose();
    await pumpEventQueue(times: 50);

    final app = await launch(_now);
    addTearDown(app.dispose);
    final opened = await open(app, _chat);
    for (final row in soundsOf(opened)) {
      expect(row.reactions?.counts.single.reaction, _thumb);
    }
    expect(rowsOf(opened), hasLength(_now + 4));
    expect(
      [for (final row in rowsOf(opened).skip(_now)) row.content],
      ['Posted 1', 'Posted 2', 'Posted 3', 'Posted 4'],
    );
  });
}

/// A chat's shipped [messages].
final class _Shipped implements ChatSeed {
  const _Shipped(this.messages);

  final List<IChatMessage> messages;

  @override
  int get count => messages.length;

  @override
  IChatMessage? get newest => messages.lastOrNull;

  @override
  Future<List<IChatMessage>> read(
    int fromId,
    int toId, {
    bool inPlace = false,
  }) async => [
    for (final message in messages)
      if (message.id >= fromId && message.id <= toId) message,
  ];
}
