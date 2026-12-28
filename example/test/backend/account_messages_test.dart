/// The user's messages, edits, deletes and read marks, sent to a server: how
/// each is answered, what the server then tells every device of it, and what
/// asking again after a refusal or a lost answer does.
///
/// **Seam:** `AccountMessages`, the contract over each backend's senders,
/// read back through its `SyncSource`; then what the Supabase one alone does.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_commands.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_commands_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_messages_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_session_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/sync_source_supabase.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_message_cache_codec.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show PublishItemRefs;

import '../support/backend_server_fake.dart';
import '../support/backend_transport_fake.dart';
import '../support/test_account.dart';

/// One backend under the contract: a chat with [newest] messages stored, and
/// the server's switches.
typedef _Rig = ({
  AccountMessages messages,
  SyncSource source,
  ChatId chat,

  /// The user's name, which their messages go out under.
  String user,

  /// The text of a message the log carries, in the server's own form.
  String Function(CachedMessage message) textOf,

  /// Cuts the server off, or back.
  void Function({required bool reachable}) reach,

  /// Makes the server refuse the next of a kind of call.
  void Function(_Call call) refuseNext,

  /// Lets a refusal that lasts until it is lifted go.
  void Function() allow,
});

enum _Call { send, edit, delete }

Future<_Rig> _supabase() async {
  final server = BackendServer$Fake();
  final joined = BackendSession(
    client: server.client,
    store: FakeKeyValueStore(),
  );
  final source = SyncSource$Supabase(
    client: server.client,
    session: joined,
    describe: BundledPacks.describe,
  );
  addTearDown(source.dispose);
  await joined.userId();
  return (
    messages: AccountMessages$Supabase(
      server.client,
      session: AccountSession$Supabase(joined, url: 'http://fake.backend'),
      commands: AccountCommands$Supabase(server.client),
    ),
    source: source,
    chat: const ChatId.ofBackend(1),
    user: 'user1',
    textOf: (CachedMessage message) =>
        (const ChatMessageCacheCodec().decode(message) as ChatMessage$User)
            .content,
    reach: ({required bool reachable}) => server.reachable = reachable,
    refuseNext: (_Call call) =>
        server.refuse[switch (call) {
              _Call.send => 'send_message',
              _Call.edit => 'edit_message',
              _Call.delete => 'delete_message',
            }] =
            'forbidden',
    allow: server.refuse.clear,
  );
}

Future<_Rig> _fake() async {
  const chat = ChatId('ada');
  final server = ChatServer$Fake(
    seed: TestAccount.of(shipped: 20, const [
      SeedChat(id: chat, title: 'Ada', kind: ChatDeliveryKind.privateChat),
    ]),
  )..open(chat, nextId: 20);
  addTearDown(server.dispose);
  final log = await SyncSource$Fake.load(
    server: server,
    describe: BundledPacks.describe,
  );
  addTearDown(log.dispose);
  var up = true;
  server.requests.isCut = () => !up;
  return (
    messages: AccountMessages$Fake(
      server,
      rows: ChatServerRows(OutgoingMedia()),
      commands: AccountCommands$Fake(server, log),
    ),
    source: log,
    chat: chat,
    user: TestAccount.me.name,
    textOf: (CachedMessage message) =>
        server.bodies.codec.decode(message.body).body,
    reach: ({required bool reachable}) => up = reachable,
    refuseNext: (_Call call) => server.script(chat, switch (call) {
      _Call.send => ChatServerScript.reject,
      _Call.edit => ChatServerScript.rejectEdit,
      _Call.delete => ChatServerScript.rejectDelete,
    }),
    // Each refusal is one call's.
    allow: () {},
  );
}

void main() {
  for (final (name, make) in [
    (r'AccountMessages$Supabase', _supabase),
    (r'AccountMessages$Fake', _fake),
  ]) {
    group('$name:', () => _contract(make));
  }

  group(r'AccountMessages$Supabase:', _supabaseOnly);

  test(r'AccountMessages$Fake: a send into a chat the user was taken out of '
      'is denied as one, and nothing is stored', () async {
    const team = ChatId('team');
    final server = ChatServer$Fake(
      seed: TestAccount.of(shipped: 0, const [
        SeedChat(id: team, title: 'Team', kind: ChatDeliveryKind.group),
      ]),
    )..open(team, nextId: 0);
    addTearDown(server.dispose);
    final messages = AccountMessages$Fake(
      server,
      rows: ChatServerRows(OutgoingMedia()),
    );
    server.removeFromChat(team);

    expect(
      await messages.sender.send(_send(team, 'c1', 'Hi')),
      isA<OutgoingSendAnswer$Denied<OutgoingPayload>>().having(
        (answer) => answer.reason,
        'reason',
        const DenialReason.noWriteAccess(
          WriteAccess.custom(ChatRights.removedAccess),
        ),
      ),
    );
    expect(server.history(team), isEmpty);
  });

  for (final (kind, action) in [
    (MediaItemKind.photo, CapabilityAction.sendPhoto),
    (MediaItemKind.video, CapabilityAction.sendVideo),
    (MediaItemKind.audio, CapabilityAction.sendAudio),
    (MediaItemKind.voice, CapabilityAction.sendVoice),
    (MediaItemKind.round, CapabilityAction.sendRoundVideo),
  ]) {
    test('AccountMessages\$Fake: a refused send of media (${kind.value}) names '
        'its own right', () async {
      const team = ChatId('team');
      final server = ChatServer$Fake(
        seed: TestAccount.of(shipped: 0, const [
          SeedChat(id: team, title: 'Team', kind: ChatDeliveryKind.group),
        ]),
      )..open(team, nextId: 0);
      addTearDown(server.dispose);
      final messages = AccountMessages$Fake(
        server,
        rows: ChatServerRows(OutgoingMedia()),
      );
      server.removeFromChat(team);

      expect(
        await messages.sender.send(
          _send(
            team,
            'c1',
            '',
            items: [
              OutgoingMediaItem(
                mediaKey: const MediaKey.remote('local:1'),
                kind: kind,
              ),
            ],
          ),
        ),
        isA<OutgoingSendAnswer$Denied<OutgoingPayload>>().having(
          (answer) => answer.action,
          'action',
          action,
        ),
      );
    });
  }
}

OutgoingSendRequest<OutgoingPayload> _send(
  ChatId chat,
  String id,
  String body, {
  List<OutgoingMediaItem> items = const [],
  String user = 'user1',
}) => OutgoingSendRequest(
  chatId: chat,
  clientMessageId: ClientMessageId(id),
  payload: OutgoingPayload(sender: user, body: body, items: items),
  items: {
    for (final (index, item) in items.indexed)
      MediaItemId('item-$index'): PublishItemRefs(key: item.mediaKey),
  },
  attempt: 1,
);

OutgoingEditRequest<MessageEdit> _edit(
  ChatId chat,
  EditTarget target,
  String body,
) => OutgoingEditRequest(
  chatId: chat,
  target: target,
  id: EditId('edit-$body'),
  edit: MessageEdit(body: body),
);

ChatActionRequest _act(ChatId chat, ChatAction action) => ChatActionRequest(
  chatId: chat,
  id: const ActionId('action'),
  action: action,
);

void _contract(Future<_Rig> Function() make) {
  late _Rig rig;
  late SyncState from;
  setUp(() async {
    rig = await make();
    from = await rig.source.state();
  });

  // What the server told the account's devices since the test began.
  Future<List<SyncUpdate>> told() async =>
      switch (await rig.source.difference(from)) {
        Difference$Complete(:final updates) => updates,
        Difference$Empty() => const [],
        final other => fail('$other'),
      };
  Future<List<SyncUpdate$NewMessage>> stored() async => [
    ...(await told()).whereType<SyncUpdate$NewMessage>(),
  ];
  Future<OutgoingSendResult<OutgoingPayload>> sent(
    String id,
    String body,
  ) async =>
      await rig.messages.sender.send(_send(rig.chat, id, body, user: rig.user))
          as OutgoingSendResult<OutgoingPayload>;

  test('a send is answered with the message as stored, and comes back with '
      'its client message id', () async {
    final answer = await sent('cm1', 'Hello');

    expect(answer.serverDate, isNotNull);
    expect(answer.payloadAsStored?.body, 'Hello');
    final [echo] = await stored();
    expect(echo.message.id, answer.serverMessageId);
    expect(echo.clientMessageId, 'cm1');
    expect(echo.outgoing, isTrue);
  });

  test('sends are numbered in the order they came', () async {
    final first = await sent('cm1', 'one');
    final second = await sent('cm2', 'two');
    expect(second.serverMessageId, first.serverMessageId! + 1);
  });

  test('a send asked again under its client message id is the message stored '
      'the first time', () async {
    final first = await sent('cm1', 'Hello');
    final again = await sent('cm1', 'Hello');
    expect(again.serverMessageId, first.serverMessageId);
    expect(await stored(), hasLength(1));
  });

  test('a refused send can be tried again, and is stored then', () async {
    rig.refuseNext(_Call.send);
    expect(
      await rig.messages.sender.send(
        _send(rig.chat, 'cm1', 'Hello', user: rig.user),
      ),
      isA<OutgoingSendAnswer$Rejected<OutgoingPayload>>().having(
        (answer) => answer.retryable,
        'retryable',
        isTrue,
      ),
    );
    expect(await stored(), isEmpty);
    rig.allow();
    await sent('cm1', 'Hello');
    expect(await stored(), hasLength(1));
  });

  test('a message cancelled before it was stored is deleted by its client '
      'message id all the same, and so is one stored after all', () async {
    final delete = _act(
      rig.chat,
      const ChatAction.delete(
        EditTarget.outgoing(ClientMessageId('cm1')),
        forEveryone: true,
      ),
    );
    expect(
      await rig.messages.actions.send(delete),
      isA<ChatActionAnswer$Applied>(),
    );
    final id = (await sent('cm1', 'Hello')).serverMessageId!;
    expect(
      await rig.messages.actions.send(delete),
      isA<ChatActionAnswer$Applied>(),
    );
    expect((await told()).last, _deleted(rig.chat, id));
  });

  for (final (name, targetOf) in <(String, EditTarget Function(int id))>[
    ('server id', EditTarget.sent),
    (
      'client message id',
      (_) => const EditTarget.outgoing(ClientMessageId('cm1')),
    ),
  ]) {
    test('an edit of a message by its $name changes its text', () async {
      final id = (await sent('cm1', 'Hello')).serverMessageId!;
      expect(
        await rig.messages.edits.send(_edit(rig.chat, targetOf(id), 'Bye')),
        isA<OutgoingEditAnswer$Applied>(),
      );
      final update = (await told()).last;
      expect(
        update,
        isA<SyncUpdate$EditMessage>().having(
          (edit) => edit.message.id,
          'id',
          id,
        ),
      );
      expect(rig.textOf((update as SyncUpdate$EditMessage).message), 'Bye');
    });

    test('a delete of a message by its $name takes it away, and again '
        'changes nothing', () async {
      final id = (await sent('cm1', 'Hello')).serverMessageId!;
      final delete = _act(
        rig.chat,
        ChatAction.delete(targetOf(id), forEveryone: true),
      );
      expect(
        await rig.messages.actions.send(delete),
        isA<ChatActionAnswer$Applied>(),
      );
      expect((await told()).last, _deleted(rig.chat, id));
      expect(
        await rig.messages.actions.send(delete),
        isA<ChatActionAnswer$Applied>(),
      );
    });
  }

  test('a refused edit and a refused delete leave the message as it '
      'was', () async {
    final id = (await sent('cm1', 'Hello')).serverMessageId!;
    final before = await told();
    rig.refuseNext(_Call.edit);
    expect(
      await rig.messages.edits.send(
        _edit(rig.chat, EditTarget.sent(id), 'Bye'),
      ),
      isA<OutgoingEditAnswer$Rejected>(),
    );
    rig
      ..allow()
      ..refuseNext(_Call.delete);
    expect(
      await rig.messages.actions.send(
        _act(
          rig.chat,
          ChatAction.delete(EditTarget.sent(id), forEveryone: true),
        ),
      ),
      isA<ChatActionAnswer$Rejected>(),
    );
    expect(await told(), hasLength(before.length));
  });

  test('a read mark is the chat\'s on every device', () async {
    final id = (await sent('cm1', 'Hello')).serverMessageId!;
    expect(
      await rig.messages.actions.send(_act(rig.chat, ChatAction.readMark(id))),
      isA<ChatActionAnswer$Applied>(),
    );
    expect(
      (await told()).last,
      isA<SyncUpdate$ReadInbox>().having((read) => read.maxId, 'maxId', id),
    );
  });

  test('a chat list command goes to the account', () async {
    expect(
      await rig.messages.actions.send(
        _act(rig.chat, const ChatAction.markUnread(unread: true)),
      ),
      isA<ChatActionAnswer$Applied>(),
    );
    final [chat] = await rig.source.chatsById([rig.chat]);
    expect(chat.markedUnread, isTrue);
  });

  test('with the server cut off nothing is refused and nothing is '
      'changed', () async {
    final id = (await sent('cm1', 'Hello')).serverMessageId!;
    final before = await told();
    rig.reach(reachable: false);
    expect(
      await rig.messages.sender.send(
        _send(rig.chat, 'cm2', 'Again', user: rig.user),
      ),
      isA<OutgoingSendAnswer$Unreachable<OutgoingPayload>>(),
    );
    expect(
      await rig.messages.edits.send(
        _edit(rig.chat, EditTarget.sent(id), 'Bye'),
      ),
      isA<OutgoingEditAnswer$Unreachable>(),
    );
    for (final action in [
      ChatAction.delete(EditTarget.sent(id), forEveryone: true),
      ChatAction.readMark(id),
      const ChatAction.markUnread(unread: true),
    ]) {
      expect(
        await rig.messages.actions.send(_act(rig.chat, action)),
        isA<ChatActionAnswer$Unreachable>(),
      );
    }
    rig.reach(reachable: true);
    expect(await told(), hasLength(before.length));
  });
}

Matcher _deleted(ChatId chat, int id) => isA<SyncUpdate$DeleteMessages>()
    .having((update) => update.chat, 'chat', chat)
    .having((update) => update.ids, 'ids', [id]);

void _supabaseOnly() {
  const chat = ChatId.ofBackend(1);

  late Future<Object?> Function(String name, Map<String, Object?> body) answer;
  late BackendTransport$Fake transport;
  late AccountMessages$Supabase messages;

  setUp(() async {
    transport = BackendTransport$Fake(
      invoke: (name, body) async =>
          (await answer(name, body))! as Map<String, dynamic>,
      rpc: (name, body) => name == 'join_demo'
          ? {
              'user_id': 1,
              'state': {'pts': 0, 'date': 0},
            }
          : answer(name, body),
    );
    final joined = BackendSession(
      client: transport.client,
      store: FakeKeyValueStore(),
    );
    await joined.userId();
    transport.calls.clear();
    messages = AccountMessages$Supabase(
      transport.client,
      session: AccountSession$Supabase(joined, url: 'http://fake.backend'),
      commands: AccountCommands$Supabase(transport.client),
      writeTag: 'client-a',
    );
  });

  Map<String, Object?> stored(String content) => {
    'message': {
      'id': 10005,
      'chat_id': 1,
      'sender_id': 1,
      'created_at': 1583108356,
      'updated_at': 1583108356,
      'kind': 0,
      'flags': 0,
      'reply_to_id': null,
      'content': content,
      'rich_content': null,
      'extra': {'legacy_sender': 'alice'},
    },
  };

  test('the rows sit at the server\'s ids', () {
    expect(messages.numbering, isA<OutboxNumbering$Server>());
  });

  test('a send goes as the user, its body as given; the message is the one '
      'the server kept', () async {
    const body = '[a.com](https://a.com)  ';
    const kept = '[a.com](https://a.com) [@bob](username:bob)';
    answer = (_, _) async => stored(kept);

    final result =
        await messages.sender.send(_send(chat, 'cm1', body))
            as OutgoingSendResult<OutgoingPayload>;

    final (function, sent) = transport.calls.single;
    expect(function, 'send_message');
    expect(sent, {
      'chat_id': 1,
      'content': body,
      'sender_id': 1,
      'client_message_id': 'cm1',
    });
    expect(result.serverMessageId, 10005);
    expect(result.payloadAsStored?.body, kept);
    expect(
      result.serverDate,
      DateTime.fromMillisecondsSinceEpoch(1583108356000, isUtc: true),
    );
  });

  test('a body the server returns with no entity is detected once', () async {
    answer = (_, _) async => stored('see https://example.com');
    final result =
        await messages.sender.send(_send(chat, 'cm1', 'x'))
            as OutgoingSendResult<OutgoingPayload>;
    expect(
      result.payloadAsStored?.body,
      'see [https://example.com](https://example.com)',
    );
  });

  for (final (kind, action) in [
    (MediaItemKind.photo, CapabilityAction.sendPhoto),
    (MediaItemKind.video, CapabilityAction.sendVideo),
    (MediaItemKind.animation, CapabilityAction.sendAnimation),
    (MediaItemKind.file, CapabilityAction.sendFile),
    (MediaItemKind.audio, CapabilityAction.sendAudio),
    (MediaItemKind.voice, CapabilityAction.sendVoice),
    (MediaItemKind.round, CapabilityAction.sendRoundVideo),
  ]) {
    test('media (${kind.value}) is denied without a call: the server takes '
        'text alone', () async {
      answer = (name, _) => fail('unexpected $name');
      final result = await messages.sender.send(
        _send(
          chat,
          'cm1',
          'A caption',
          items: [
            OutgoingMediaItem(
              mediaKey: const MediaKey.remote('local:1'),
              kind: kind,
            ),
          ],
        ),
      );
      expect(
        result,
        isA<OutgoingSendAnswer$Denied<OutgoingPayload>>()
            .having((denied) => denied.action, 'action', action)
            .having(
              (denied) => denied.reason,
              'reason',
              const DenialReason.everyone(),
            ),
      );
    });
  }

  test('a chat of another server is refused without a call', () async {
    answer = (name, _) => fail('unexpected $name');
    const other = ChatId('ada');
    expect(
      await messages.sender.send(_send(other, 'cm1', 'x')),
      isA<OutgoingSendAnswer$Rejected<OutgoingPayload>>().having(
        (answer) => answer.reason,
        'reason',
        AccountCommandOutcome.unknownChat,
      ),
    );
    expect(
      await messages.actions.send(_act(other, const ChatAction.readMark(3))),
      isA<ChatActionAnswer$Rejected>(),
    );
    expect(
      await messages.edits.send(_edit(other, const EditTarget.sent(3), 'x')),
      isA<OutgoingEditAnswer$Rejected>(),
    );
  });

  test('a read mark carries this client\'s write tag', () async {
    answer = (_, _) async => const <String, Object?>{};
    await messages.actions.send(_act(chat, const ChatAction.readMark(10004)));
    final (function, sent) = transport.calls.single;
    expect(function, 'read_history');
    expect(sent, {
      'p_chat_id': 1,
      'p_max_id': 10004,
      'p_write_tag': 'client-a',
    });
  });

  Object? error(String slug, {int? retryAfterMs}) => {
    'error': {
      'code': 1,
      'slug': slug,
      'message': 'no',
      'retry_after_ms': ?retryAfterMs,
    },
  };

  // How every sender reads a failure: only a refusal the user must see is
  // one; what may pass is unreachable, with the wait the server asked for.
  for (final (name, fails, refused, wait)
      in <(String, Object? Function(), String?, Duration?)>[
        for (final slug in [
          'internal_error',
          'service_unavailable',
          'database_error',
        ])
          (slug, () => error(slug), null, null),
        (
          'rate_limited with a wait',
          () => error('rate_limited', retryAfterMs: 4000),
          null,
          const Duration(seconds: 4),
        ),
        for (final slug in ['message_too_large', 'chat_not_found', 'forbidden'])
          (slug, () => error(slug), slug, null),
        (
          'a timeout',
          () => throw const BackendFailure.unreachable('timed out'),
          null,
          null,
        ),
        (
          "a body that is not the function's",
          () => throw const FormatException('a page'),
          null,
          null,
        ),
      ]) {
    test('$name reads as ${refused == null ? 'unreachable' : 'a refusal'} '
        'from every sender', () async {
      answer = (_, _) async => fails();
      final send = await messages.sender.send(_send(chat, 'cm1', 'x'));
      final edit = await messages.edits.send(
        _edit(chat, const EditTarget.sent(3), 'x'),
      );
      final delete = await messages.actions.send(
        _act(
          chat,
          const ChatAction.delete(EditTarget.sent(3), forEveryone: true),
        ),
      );
      final (sendReason, sendWait) = switch (send) {
        OutgoingSendAnswer$Rejected(:final reason) => (reason, null),
        OutgoingSendAnswer$Unreachable(:final retryAfter) => (null, retryAfter),
        _ => fail('$send'),
      };
      final (editReason, editWait) = switch (edit) {
        OutgoingEditAnswer$Rejected(:final code) => (code, null),
        OutgoingEditAnswer$Unreachable(:final retryAfter) => (null, retryAfter),
        _ => fail('$edit'),
      };
      final (deleteReason, deleteWait) = switch (delete) {
        ChatActionAnswer$Rejected(:final code) => (code, null),
        ChatActionAnswer$Unreachable(:final retryAfter) => (null, retryAfter),
        ChatActionAnswer$Applied() => fail('applied'),
      };
      expect([sendReason, editReason, deleteReason], everyElement(refused));
      expect([sendWait, editWait, deleteWait], everyElement(wait));
    });
  }

  test('an answer whose field has another type reads as unreachable', () async {
    answer = (_, _) async => {'message': 'words'};
    expect(
      await messages.sender.send(_send(chat, 'cm1', 'x')),
      isA<OutgoingSendAnswer$Unreachable<OutgoingPayload>>(),
    );
    expect(
      await messages.edits.send(_edit(chat, const EditTarget.sent(3), 'x')),
      isA<OutgoingEditAnswer$Unreachable>(),
    );
  });

  test('a read mark refused is a refusal with its slug; one not heard is '
      'unreachable', () async {
    late BackendFailure failure;
    answer = (_, _) => throw failure;
    final mark = _act(chat, const ChatAction.readMark(9));
    failure = const BackendFailure$Refused('forbidden');
    expect(
      await messages.actions.send(mark),
      isA<ChatActionAnswer$Rejected>().having(
        (answer) => answer.code,
        'code',
        'forbidden',
      ),
    );
    failure = const BackendFailure$Unreachable();
    expect(
      await messages.actions.send(mark),
      isA<ChatActionAnswer$Unreachable>(),
    );
  });
}
