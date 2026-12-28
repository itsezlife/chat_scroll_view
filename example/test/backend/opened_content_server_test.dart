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
import 'package:chat_scroll_view_example/src/backend/supabase/account_session_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/chat_history_remote_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/opened_content_server_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/sync_source_supabase.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show FakeKeyValueStore;
import 'package:flutter_test/flutter_test.dart';

import '../support/backend_server_fake.dart';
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

// The demo users 1, this device's, and 2 in a chat of the two.
Future<_Rig> _supabase() async {
  const room = 3;
  final server = BackendServer$Fake();
  final session = BackendSession(
    client: server.client,
    store: FakeKeyValueStore(),
  );
  final source = SyncSource$Supabase(
    client: server.client,
    session: session,
    describe: BundledPacks.describe,
  );
  await session.userId();
  final received = server.send(room);
  return (
    opened: OpenedContentServer$Supabase(server.client, session: session),
    source: source,
    history: ChatHistoryRemote$Supabase(
      server.client,
      session: AccountSession$Supabase(session, url: 'http://fake.backend'),
    ),
    chat: const ChatId.ofBackend(room),
    received: received,
    own: server.send(room, from: 1),
    peerOpens: (int id) => server.open(room, [id], user: 2),
    edit: (int id) => server.edit(room, id, content: 'Edited'),
    delete: (int id) => server.delete(room, id),
    reach: ({required bool reachable}) => server.reachable = reachable,
  );
}

void main() {
  for (final (name, make) in [
    (r'OpenedContentServer$Fake', _fake),
    (r'OpenedContentServer$Supabase', _supabase),
  ]) {
    group('$name:', () => _contract(make));
  }

  group(r'OpenedContentServer$Supabase:', () {
    late BackendServer$Fake server;
    late OpenedContentServer$Supabase opened;
    setUp(() {
      server = BackendServer$Fake();
      opened = OpenedContentServer$Supabase(
        server.client,
        session: BackendSession(
          client: server.client,
          store: FakeKeyValueStore(),
        ),
      );
    });

    test('the first call of a launch joins before it asks, the ids in '
        'order', () async {
      await opened.open(const ChatId.ofBackend(3), {9, 4});
      expect(server.calls.map((call) => call.$1), [
        'sign_in',
        'join_demo',
        'open_content',
      ]);
      expect(server.calls.last.$2, {
        'p_chat_id': 3,
        'p_message_ids': [4, 9],
      });
    });

    test('a session that is over is to be asked again; a chat the user is not '
        'in is refused', () async {
      server.refuse['open_content'] = 'unauthorized';
      await expectLater(
        opened.open(const ChatId.ofBackend(3), {1}),
        throwsA(isA<OpenedContentUnreachable>()),
      );

      server.refuse['open_content'] = 'forbidden';
      await expectLater(
        opened.open(const ChatId.ofBackend(3), {1}),
        throwsA(isA<BackendFailure$Refused>()),
      );
    });
  });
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
