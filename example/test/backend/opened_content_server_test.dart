/// Which voices and round videos were opened, told to a server: what every
/// device of the account and the sender hear of it, and what the message
/// says from then on.
///
/// | Who opens | What | Told in the log | The message |
/// | --- | --- | --- | --- |
/// | the user | a received message | once | opened |
/// | the user | their own | nothing | as it was |
/// | someone the user sent it to | the user's own | once | opened |
/// | anyone | one opened before | nothing | opened |
/// | the user | one that is gone | nothing | – |
///
/// **Seam:** `OpenedContentServer`, the contract over each backend, read back
/// through its `SyncSource` and `ChatHistoryRemote`.
library;

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_history_remote.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_send.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/opened_content_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/backend/opened_content_server.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_account.dart';

/// One backend with a chat of a [received] message and the user's [own].
typedef _Rig = ({
  OpenedContentServer opened,
  SyncSource source,
  ChatHistoryRemote history,
  ChatId chat,
  int received,
  int own,

  /// Someone the user sent the message to opens it.
  void Function(int id) peerOpens,
  void Function(int id) edit,
  void Function(int id) delete,
  void Function({required bool reachable}) reach,
});

Future<_Rig> _fake() async {
  const chat = ChatId('ada');
  final server = ChatServer$Fake(
    seed: TestAccount.of(shipped: 5, const [
      SeedChat(id: chat, title: 'Ada', kind: ChatDeliveryKind.privateChat),
    ]),
  )..open(chat, nextId: 5);
  final log = await SyncSource$Fake.load(
    server: server,
    describe: BundledPacks.describe,
  );
  addTearDown(() {
    log.dispose();
    server.dispose();
  });
  final received = server.postPeer(chat).id;
  await server.send(
    const ChatServerSend(
      chatId: chat,
      clientMessageId: 'c1',
      sender: 'Me',
      body: 'Mine',
    ),
  );
  var up = true;
  server.requests.isCut = () => !up;
  return (
    opened: OpenedContentServer$Fake(server),
    source: log,
    history: ChatHistoryRemote$Fake(
      server,
      ChatServerRows(OutgoingMedia()),
      withSent: true,
    ),
    chat: chat,
    received: received,
    own: received + 1,
    peerOpens: (int id) => server.peerOpens(chat, id),
    edit: (int id) => server.editMessage(chat, id, body: 'Edited'),
    delete: (int id) => server.deleteMessages(chat, [id]),
    reach: ({required bool reachable}) => up = reachable,
  );
}

void main() {
  for (final (name, make) in [(r'OpenedContentServer$Fake', _fake)]) {
    group('$name:', () => _contract(make));
  }
}

void _contract(Future<_Rig> Function() make) {
  late _Rig rig;
  setUp(() async => rig = await make());

  // What the log told while [act] ran.
  Future<List<SyncUpdate>> toldOf(Future<void> Function() act) async {
    final before = await rig.source.state();
    await act();
    return switch (await rig.source.difference(before)) {
      Difference$Complete(:final updates) => updates,
      Difference$Empty() => const [],
      final other => throw StateError('$other'),
    };
  }

  Future<bool> isOpened(int id) async {
    final span = await rig.history.span(rig.chat, fromId: id, toId: id);
    return (span.messages.single as ChatMessage$User).contentOpened;
  }

  Matcher opened(int id) => isA<SyncUpdate$ContentOpened>()
      .having((update) => update.chat, 'chat', rig.chat)
      .having((update) => update.ids, 'ids', [id]);

  test('the user opens a received message: told once, and the message says '
      'so', () async {
    expect(await isOpened(rig.received), isFalse);

    final told = await toldOf(() => rig.opened.open(rig.chat, {rig.received}));

    expect(told, [opened(rig.received)]);
    expect(await isOpened(rig.received), isTrue);
    expect(
      await toldOf(() => rig.opened.open(rig.chat, {rig.received})),
      isEmpty,
      reason: 'asked again',
    );
  });

  test('the user\'s own message is opened by whom it was sent to, not by the '
      'user', () async {
    expect(await toldOf(() => rig.opened.open(rig.chat, {rig.own})), isEmpty);
    expect(await isOpened(rig.own), isFalse);

    final told = await toldOf(() async => rig.peerOpens(rig.own));

    expect(told, [opened(rig.own)]);
    expect(await isOpened(rig.own), isTrue);
  });

  test('an edit of an opened message leaves it opened', () async {
    await rig.opened.open(rig.chat, {rig.received});

    final told = await toldOf(() async => rig.edit(rig.received));

    expect(told, [
      isA<SyncUpdate$EditMessage>().having(
        (update) => update.message.contentOpened,
        'contentOpened',
        isTrue,
      ),
    ]);
  });

  test('a message that is gone is passed over, the others opened', () async {
    rig.delete(rig.own);

    final told = await toldOf(
      () => rig.opened.open(rig.chat, {rig.received, rig.own, 99}),
    );

    expect(told, [opened(rig.received)]);
  });

  test('a server not reached says so, and nothing is opened', () async {
    rig.reach(reachable: false);
    await expectLater(
      rig.opened.open(rig.chat, {rig.received}),
      throwsA(isA<OpenedContentUnreachable>()),
    );

    rig.reach(reachable: true);
    expect(await isOpened(rig.received), isFalse);
  });
}
