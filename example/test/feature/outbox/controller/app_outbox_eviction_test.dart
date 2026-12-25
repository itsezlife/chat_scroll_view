// The viewport evicts a chunk it no longer shows and refetches it on the way
// back; these tests do the eviction by hand, through the engine's internal
// chunk addressing.
// ignore_for_file: implementation_imports, invalid_use_of_internal_member

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatDataSource, IChatMessage;
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_chunk.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/comments_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_media_messages.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const chat = ChatId('c1');
  const history = 20;

  late FakeOutboxTransfers transfers;
  late ChatServer$Fake server;
  late AppOutbox demo;
  late GeneratedChatDataSource source;

  setUp(() {
    transfers = FakeOutboxTransfers();
    server = ChatServer$Fake(seed: TestAccount.seed, peerDelay: Duration.zero);
    demo = TestOutbox.over(
      transfers,
      server: server,
      latency: AccountMessages$Fake.defaultLatency,
    );
    source = GeneratedChatDataSource(messageCount: history);
  });

  tearDown(() async {
    await demo.dispose();
  });

  Future<OutboxChat> openChat() async {
    final bound = demo.chat(chat);
    await bound.bind(source).restore();
    return bound;
  }

  PreparedMedia prepared(String path) => PreparedMedia(
    kind: PreparedKind.photo,
    path: path,
    isOriginal: false,
    byteSize: 100,
  );

  void sendPhoto(OutboxChat bound) => bound.sendPlanned(
    [PlannedSend.single(AttachItems.photo('p1'), form: SendForm.media)],
    bodies: ['photo'],
    prepared: {const AttachItemId('p1'): prepared('/p1.jpg')},
  );

  Future<void> publish() async {
    transfers.setState(
      transfers.jobs.last.id,
      const PublishJobState.publishing(),
    );
    await pumpEventQueue();
  }

  // Drops the newest row's chunk, as the viewport does far from it, and
  // asks the source for it again, as the viewport does on the way back.
  Future<List<IChatMessage>> refetchTail(ChatDataSource of) {
    final chunk = ChatScrollChunk.chunkOf(of.newestKnownId!);
    of.evictChunk(chunk);
    final first = ChatScrollChunk.firstIdOf(chunk);
    return of.fetchRange(
      fromId: first,
      toId: first + ChatScrollChunk.kSize - 1,
    );
  }

  ChatMessage$User? rowIn(List<IChatMessage> rows, int id) =>
      switch (rows.where((row) => row.id == id).singleOrNull) {
        final ChatMessage$User message => message,
        _ => null,
      };

  test('a sent text and a sent photo are served back', () async {
    final bound = await openChat();
    bound.sendText('hello');
    await pumpEventQueue();
    sendPhoto(bound);
    await pumpEventQueue();
    await publish();

    final rows = await refetchTail(source);

    expect(rowIn(rows, history)?.content, contains('hello'));
    expect(rowIn(rows, history + 1)?.content, contains('photo'));
    expect(rowIn(rows, history + 1)?.media, hasLength(1));
  });

  test('a peer delivered while a send uploads is served back, the sent row '
      'above it', () async {
    final bound = await openChat();
    server.script(chat, ChatServerScript.peer);
    sendPhoto(bound);
    await pumpEventQueue();
    await publish();

    final rows = await refetchTail(source);

    expect(rowIn(rows, history)?.sender, ChatServer$Fake.peerName);
    expect(rowIn(rows, history + 1)?.content, contains('photo'));
  });

  test(
    'a row still sending is not served: the engine keeps its chunk',
    () async {
      final bound = await openChat();
      sendPhoto(bound);
      await pumpEventQueue();

      expect(source.keepsChunk(ChatScrollChunk.chunkOf(history)), isTrue);
      final rows = await refetchTail(source);
      expect(rows.where((row) => row.id >= history), isEmpty);
    },
  );

  test('a deleted sent row is not served back', () async {
    final bound = await openChat();
    bound.sendText('gone');
    await pumpEventQueue();
    bound.sendText('kept');
    await pumpEventQueue();

    source.removeMessages([history]);
    source.finalizeRemoval(history);
    final rows = await refetchTail(source);

    expect(rowIn(rows, history), isNull);
    expect(rowIn(rows, history + 1)?.content, contains('kept'));
  });

  test('the history put back after a restart is served back', () async {
    final storage = FakeKeyValueStore();
    await demo.dispose();
    demo = TestOutbox.over(
      transfers,
      server: server,
      positions: OutgoingPositionStore(storage),
      localIds: LocalIdStore(storage),
      latency: AccountMessages$Fake.defaultLatency,
    );
    final bound = await openChat();
    bound.sendText('before the restart');
    await pumpEventQueue();

    final next = GeneratedChatDataSource(messageCount: history);
    addTearDown(next.dispose);
    final restarted = TestOutbox.over(
      transfers,
      server: server,
      positions: OutgoingPositionStore(storage),
      localIds: LocalIdStore(storage),
      latency: AccountMessages$Fake.defaultLatency,
    );
    addTearDown(restarted.dispose);
    await restarted.chat(chat).bind(next).restore();
    expect(
      (next.getMessage(history) as ChatMessage$User?)?.content,
      contains('before the restart'),
    );

    final rows = await refetchTail(next);

    expect(rowIn(rows, history)?.content, contains('before the restart'));
  });

  test('in a chat of ten thousand messages', () async {
    source = GeneratedChatDataSource(messageCount: 10000);
    final bound = await openChat();
    bound.sendText('hello');
    await pumpEventQueue();

    final rows = await refetchTail(source);

    expect(rowIn(rows, 10000)?.content, contains('hello'));
    expect(rowIn(rows, 9999), isNotNull);
  });
  test("the default chat's source serves a sent row back", () async {
    final comments = await CommentsDataSource.load(
      tailMedia: SeedMediaMessages.all,
      fetchDelay: Duration.zero,
    );
    addTearDown(comments.dispose);
    final bound = demo.chat(chat);
    await bound.bind(comments).restore();
    final at = comments.nextInsertId;
    bound.sendText('hello');
    await pumpEventQueue();

    final rows = await refetchTail(comments);

    expect(rowIn(rows, at)?.content, contains('hello'));
    expect(rowIn(rows, at - 1), isNotNull, reason: 'the bundled tail too');
  });
}
