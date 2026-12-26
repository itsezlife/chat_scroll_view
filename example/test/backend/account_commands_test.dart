/// The user's changes to their account, sent to a server: what each command
/// does there, seen in the chat list the same server answers, and how a
/// refusal and a server not reached are told.
///
/// **Seam:** `AccountCommands`, the contract over `AccountCommands$Fake`
/// (a `SyncSource$Fake`) and `AccountCommands$Supabase` (the in-memory
/// `BackendServer$Fake`), read back through each one's `SyncSource`; then the
/// Supabase one's calls.
library;

import 'package:chat_outbox/chat_outbox.dart' show ChatAction, EditTarget;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_commands.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/account_commands_supabase.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/sync_source_supabase.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/backend_server_fake.dart';
import '../support/test_account.dart';

/// One backend under the contract: a group and a direct chat whose other
/// user is not a contact yet, and a switch that cuts the server.
typedef _Rig = ({
  AccountCommands commands,
  SyncSource source,
  ChatId group,
  ChatId other,
  ChatId direct,
  void Function({required bool reachable}) reach,
});

Future<_Rig> _fake() async {
  SeedChat chat(
    ChatId id,
    ChatDeliveryKind kind, {
    List<UserId> actors = const [],
  }) => SeedChat(id: id, title: id, kind: kind, actors: actors);
  final server = ChatServer$Fake(
    seed: TestAccount.of(shipped: 1, [
      chat(const ChatId('team'), ChatDeliveryKind.group),
      chat(const ChatId('club'), ChatDeliveryKind.group),
      chat(
        const ChatId('ada'),
        ChatDeliveryKind.privateChat,
        actors: const [UserId(7)],
      ),
    ]),
    peerDelay: Duration.zero,
  );
  final log = await SyncSource$Fake.load(
    server: server,
    latency: Duration.zero,
    describe: BundledPacks.describe,
  );
  addTearDown(() {
    log.dispose();
    server.dispose();
  });
  var up = true;
  return (
    commands: AccountCommands$Fake(
      log,
      cut: () => !up,
      stateLatency: Duration.zero,
      filterLatency: Duration.zero,
      contactLatency: Duration.zero,
    ),
    source: log,
    group: const ChatId('team'),
    other: const ChatId('club'),
    direct: const ChatId('ada'),
    reach: ({required bool reachable}) => up = reachable,
  );
}

Future<_Rig> _supabase() async {
  final server = BackendServer$Fake();
  final source = SyncSource$Supabase(
    client: server.client,
    session: BackendSession(client: server.client, store: FakeKeyValueStore()),
    describe: BundledPacks.describe,
  );
  addTearDown(source.dispose);
  await source.session.userId();
  return (
    commands: AccountCommands$Supabase(server.client),
    source: source,
    group: const ChatId('backend.1'),
    other: const ChatId('backend.2'),
    direct: const ChatId('backend.3'),
    reach: ({required bool reachable}) => server.reachable = reachable,
  );
}

const _done = AccountCommandOutcome.done();
const _unreachable = AccountCommandOutcome.unreachable();
const _filter = ChatFilterId(4);

void main() {
  for (final (name, make) in [
    (r'AccountCommands$Fake', _fake),
    (r'AccountCommands$Supabase', _supabase),
  ]) {
    group('$name:', () => _contract(make));
  }

  test(r'AccountCommands$Fake: a draft is kept with the server cut off too: '
      'nothing would send it again, and the row shows it', () async {
    final rig = await _fake();
    rig.reach(reachable: false);
    expect(
      await rig.commands.draft(rig.group, const RichText.plain('Hi')),
      _done,
    );
    final [group] = await rig.source.chatsById([rig.group]);
    expect(group.draft?.text.plain, 'Hi');
  });

  test(r'AccountCommands$Supabase: a draft the server was not reached with is '
      'unreachable', () async {
    final rig = await _supabase();
    rig.reach(reachable: false);
    expect(
      await rig.commands.draft(rig.group, const RichText.plain('Hi')),
      _unreachable,
    );
  });

  group(r'AccountCommands$Supabase:', () {
    late BackendServer$Fake server;
    late AccountCommands$Supabase commands;

    setUp(() async {
      server = BackendServer$Fake();
      await BackendSession(
        client: server.client,
        store: FakeKeyValueStore(),
      ).userId();
      commands = AccountCommands$Supabase(server.client);
    });

    test('a refusal carries the server\'s reason', () async {
      server.refuse['delete_chat_filter'] = 'forbidden';
      expect(
        await commands.filter(const ChatFilterWrite.delete(_filter)),
        const AccountCommandOutcome.refused('forbidden'),
      );
      server.refuse['pin_chat'] = 'pinned_limit';
      expect(
        await commands.chatState(
          const ChatId('backend.1'),
          const ChatAction.pinChat(pinned: true),
        ),
        const AccountCommandOutcome.refused('pinned_limit'),
      );
    });

    test(
      'a read mark goes with the chat\'s messages; a chat of another source is '
      'not taken',
      () async {
        expect(
          commands.chatState(
            const ChatId('backend.1'),
            const ChatAction.readMark(9),
          ),
          isNull,
        );
        expect(
          commands.chatState(
            const ChatId('ada'),
            const ChatAction.markUnread(unread: true),
          ),
          isNull,
        );
      },
    );

    test('a mute is sent as its end in Unix seconds, none for unmuted', () {
      final until = DateTime.utc(2026, 12, 25, 12);
      final rows = <(ChatMute, int?)>[
        (ChatMute.until(until), 1798200000),
        (const ChatMute.off(), null),
      ];
      for (final (mute, seconds) in rows) {
        commands.chatState(const ChatId('backend.1'), ChatAction.mute(mute));
        _expectLast(server, 'update_chat_settings', {
          'p_chat_id': 1,
          'p_settings': {'muted_until': seconds},
        });
      }
    });

    test('a save sends the whole filter, a chat of another source passed '
        'over', () async {
      final work = ChatFilter(
        id: _filter,
        title: 'Work',
        kinds: ChatFilterKinds.groups | ChatFilterKinds.bots,
        excludeRead: true,
        always: const [ChatId('backend.1'), ChatId('ada')],
        pinned: const [ChatId('backend.2')],
      );
      expect(await commands.filter(ChatFilterWrite.save(work)), _done);
      expect(server.calls.last.$1, 'save_chat_filter');
      expect(server.calls.last.$2['p_filter'], {
        'id': 4,
        'title': 'Work',
        'include_kinds': ['groups', 'bots'],
        'exclude_muted': false,
        'exclude_read': true,
        'exclude_archived': false,
        'always': [1],
        'never': <int>[],
        'pinned': [2],
      });
    });

    test('each filter write is its RPC', () async {
      final rows = <(ChatFilterWrite, String, Map<String, Object?>)>[
        (
          const ChatFilterWrite.delete(_filter),
          'delete_chat_filter',
          {'p_id': 4},
        ),
        (
          const ChatFilterWrite.order([_filter, ChatFilterId(2)]),
          'reorder_chat_filters',
          {
            'p_ids': [4, 2],
          },
        ),
        (
          const ChatFilterWrite.pin(_filter, ChatId('backend.3'), pinned: true),
          'pin_in_filter',
          {'p_filter': 4, 'p_chat_id': 3, 'p_pinned': true},
        ),
        (
          const ChatFilterWrite.pinnedOrder(_filter, [
            ChatId('backend.3'),
            ChatId('backend.1'),
          ]),
          'reorder_filter_pinned',
          {
            'p_filter': 4,
            'p_chat_ids': [3, 1],
          },
        ),
      ];
      for (final (write, function, params) in rows) {
        await commands.filter(write);
        _expectLast(server, function, params);
      }
    });

    test(
      'what names another source\'s chat is refused without a call',
      () async {
        final before = server.calls.length;
        const foreign = AccountCommandOutcome.refused(
          AccountCommandOutcome.unknownChat,
        );
        expect(
          await commands.filter(
            const ChatFilterWrite.pin(_filter, ChatId('ada'), pinned: true),
          ),
          foreign,
        );
        expect(
          await commands.draft(const ChatId('ada'), const RichText.plain('Hi')),
          foreign,
        );
        expect(server.calls.length, before);
      },
    );
  });
}

void _expectLast(
  BackendServer$Fake server,
  String function,
  Map<String, Object?> params,
) {
  expect(server.calls.last.$1, function);
  expect(server.calls.last.$2, params);
}

void _contract(Future<_Rig> Function() make) {
  late _Rig rig;
  setUp(() async => rig = await make());

  Future<ChatSummary?> chatOf(ChatId id) async =>
      (await rig.source.chatsById([id])).firstOrNull;
  Future<AccountCommandOutcome?> act(ChatId chat, ChatAction action) =>
      rig.commands.chatState(chat, action) ?? Future.value();

  test('a mark unread shows on the chat, and comes off', () async {
    expect(
      await act(rig.group, const ChatAction.markUnread(unread: true)),
      _done,
    );
    expect((await chatOf(rig.group))!.markedUnread, isTrue);
    await act(rig.group, const ChatAction.markUnread(unread: false));
    expect((await chatOf(rig.group))!.markedUnread, isFalse);
  });

  test('a mute mutes the chat, an unmute gives it back', () async {
    expect(await act(rig.group, ChatAction.mute(ChatMute.forever)), _done);
    expect((await chatOf(rig.group))!.muted, isTrue);
    await act(rig.group, const ChatAction.mute(ChatMute.off()));
    expect((await chatOf(rig.group))!.muted, isFalse);
  });

  test('an archive moves the chat to the archive and back', () async {
    expect(
      await act(rig.group, const ChatAction.archive(archived: true)),
      _done,
    );
    expect((await chatOf(rig.group))!.folder, ChatFolder.archive);
    await act(rig.group, const ChatAction.archive(archived: false));
    expect((await chatOf(rig.group))!.folder, ChatFolder.main);
  });

  test('a pin pins on top, and a pinned order orders the pinned', () async {
    expect(await act(rig.group, const ChatAction.pinChat(pinned: true)), _done);
    expect(await act(rig.other, const ChatAction.pinChat(pinned: true)), _done);
    int rankOf(ChatSummary? chat) => chat!.pinnedRank!;
    expect(
      rankOf(await chatOf(rig.other)),
      lessThan(rankOf(await chatOf(rig.group))),
    );
    // A folder's order is logged under the folder's id, no chat's.
    expect(
      await rig.commands.chatState(
        const ChatId('pinned-order-0'),
        ChatAction.pinnedOrder(ChatFolder.main, [rig.group, rig.other]),
      ),
      _done,
    );
    expect(
      rankOf(await chatOf(rig.group)),
      lessThan(rankOf(await chatOf(rig.other))),
    );
    await act(rig.group, const ChatAction.pinChat(pinned: false));
    expect((await chatOf(rig.group))!.pinnedRank, isNull);
  });

  test('a deleted chat leaves the list, however it was deleted', () async {
    expect(
      await act(rig.group, const ChatAction.deleteChat(ChatDeletion.forMe)),
      _done,
    );
    await act(rig.other, const ChatAction.deleteChat(ChatDeletion.leave));
    await act(
      rig.direct,
      const ChatAction.deleteChat(ChatDeletion.forEveryone),
    );
    final page = await rig.source.chats(limit: 10);
    expect(page.chats, isEmpty);
  });

  test('a message\'s own action is not the account\'s to take', () {
    expect(
      rig.commands.chatState(
        rig.group,
        const ChatAction.delete(EditTarget.sent(3), forEveryone: true),
      ),
      isNull,
    );
  });

  test('a filter saved is in the filters, one deleted is not', () async {
    final four = ChatFilter(
      id: _filter,
      title: 'Four',
      kinds: ChatFilterKinds.groups,
    );
    expect(await rig.commands.filter(ChatFilterWrite.save(four)), _done);
    expect((await rig.source.filters()).byId(_filter), four);
    expect(
      await rig.commands.filter(const ChatFilterWrite.delete(_filter)),
      _done,
    );
    expect((await rig.source.filters()).byId(_filter), isNull);
  });

  test('a contact is of a direct chat: added, removed, and refused for a '
      'group', () async {
    final direct = (await chatOf(rig.direct))!;
    expect(direct.contact, isFalse);
    expect(await rig.commands.contact(direct, contact: true), _done);
    expect((await chatOf(rig.direct))!.contact, isTrue);
    expect(await rig.commands.contact(direct, contact: false), _done);
    expect((await chatOf(rig.direct))!.contact, isFalse);

    expect(
      await rig.commands.contact((await chatOf(rig.group))!, contact: true),
      const AccountCommandOutcome.refused(AccountCommandOutcome.notDirect),
    );
  });

  test('a draft shows on the chat; a blank one clears it', () async {
    final id = rig.group;
    expect(
      await rig.commands.draft(id, const RichText.plain('Half a thought')),
      _done,
    );
    expect((await chatOf(rig.group))!.draft?.text.plain, 'Half a thought');
    expect(await rig.commands.draft(id, const RichText.plain('  ')), _done);
    expect((await chatOf(rig.group))!.draft, isNull);
  });

  test('with the server cut off every command is unreachable and changes '
      'nothing', () async {
    final group = (await chatOf(rig.group))!;
    final direct = (await chatOf(rig.direct))!;
    final filters = await rig.source.filters();
    rig.reach(reachable: false);
    expect([
      await act(rig.group, const ChatAction.markUnread(unread: true)),
      await act(rig.group, ChatAction.mute(ChatMute.forever)),
      await act(rig.group, const ChatAction.pinChat(pinned: true)),
      await act(rig.group, const ChatAction.archive(archived: true)),
      await act(rig.group, const ChatAction.deleteChat(ChatDeletion.leave)),
      await rig.commands.filter(
        ChatFilterWrite.save(ChatFilter(id: _filter, title: 'Four')),
      ),
      await rig.commands.contact(direct, contact: true),
    ], everyElement(_unreachable));
    rig.reach(reachable: true);
    expect(await chatOf(rig.group), group);
    expect(await chatOf(rig.direct), direct);
    expect((await rig.source.filters()).ids, filters.ids);
  });
}
