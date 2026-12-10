import 'package:chat_scroll_view/src/chat_list/chat_list_actions.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_commands.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_data_source.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// The behaviour every [ChatListCommands] must have, as a test suite to run
/// against an implementation: each command shows at once in the list it
/// patches, before any server answer.
abstract final class ChatListCommandsContract {
  /// Runs the contract against the commands [create] makes over the given
  /// chats (the server's list, with [ChatListActionPolicy.pinLimit] 5 in the
  /// main list), each with the data source the list is shown from.
  /// [create] is called once per test; [settle] lets the implementation's
  /// writes go through its fake server, if it has one.
  static void run(
    Future<({ChatListCommands commands, ChatListDataSource data})> Function(
      List<ChatSummary> chats,
    )
    create, {
    Future<void> Function()? settle,
  }) {
    group('ChatListCommands contract', () {
      final top = ChatTopMessage(
        id: 9,
        sender: 'peer',
        date: DateTime.utc(2026, 12, 9),
        preview: MessagePreview.text('hi'),
        outgoing: false,
      );
      ChatSummary chat(
        String id, {
        int unread = 0,
        bool marked = false,
        int? pinnedRank,
        bool muted = false,
        ChatFolder folder = ChatFolder.main,
      }) => ChatSummary(
        chat: CachedChatId(id),
        title: id,
        topMessage: top,
        unreadCount: unread,
        markedUnread: marked,
        pinnedRank: pinnedRank,
        muted: muted,
        folder: folder,
      );

      Future<void> settled() async => settle?.call();

      ChatSummary? shown(ChatListDataSource data, String id) =>
          data.chatOf(CachedChatId(id));

      test('mark read: nothing unread, not marked', () async {
        final (:commands, :data) = await create([
          chat('a', unread: 3),
          chat('b', marked: true),
        ]);
        expect(
          commands.markRead([const CachedChatId('a'), const CachedChatId('b')]),
          const ChatListCommandResult.done(),
        );
        for (final id in ['a', 'b']) {
          expect(shown(data, id)!.unreadCount, 0, reason: id);
          expect(shown(data, id)!.markedUnread, isFalse, reason: id);
        }
        await settled();
      });

      test('mark unread: marked', () async {
        final (:commands, :data) = await create([chat('a')]);
        commands.markUnread([const CachedChatId('a')]);
        expect(shown(data, 'a')!.markedUnread, isTrue);
        await settled();
      });

      test('pin: on top of the pinned ones; unpin', () async {
        final (:commands, :data) = await create([
          chat('a'),
          chat('b', pinnedRank: 0),
        ]);
        commands.setPinned([const CachedChatId('a')], pinned: true);
        expect([for (final c in data.chats) c.chat.value], ['a', 'b']);
        commands.setPinned([const CachedChatId('b')], pinned: false);
        expect(shown(data, 'b')!.pinnedRank, isNull);
        await settled();
      });

      test(
        'reorder pinned: the folder\'s pinned chats in the order given',
        () async {
          final (:commands, :data) = await create([
            chat('a', pinnedRank: 0),
            chat('b', pinnedRank: 1),
            chat('c', pinnedRank: 2),
            chat('d'),
          ]);
          expect(
            commands.reorderPinned([
              const CachedChatId('c'),
              const CachedChatId('a'),
              const CachedChatId('b'),
            ]),
            const ChatListCommandResult.done(),
          );
          expect(
            [for (final c in data.chats) c.chat.value],
            ['c', 'a', 'b', 'd'],
          );
          await settled();
        },
      );

      test('pin past the limit: refused, nothing pinned', () async {
        final (:commands, :data) = await create([
          for (var i = 0; i < 4; i++) chat('p$i', pinnedRank: i),
          chat('a'),
          chat('b'),
        ]);
        expect(
          commands.setPinned([
            const CachedChatId('a'),
            const CachedChatId('b'),
          ], pinned: true),
          const ChatListCommandResult.pinLimit(5),
        );
        expect(shown(data, 'a')!.pinnedRank, isNull);
        expect(shown(data, 'b')!.pinnedRank, isNull);
        expect(
          commands.setPinned([const CachedChatId('a')], pinned: true),
          const ChatListCommandResult.done(),
        );
        await settled();
      });

      test('mute and unmute', () async {
        final (:commands, :data) = await create([chat('a')]);
        commands.setMuted([const CachedChatId('a')], ChatMute.forever);
        expect(shown(data, 'a')!.muted, isTrue);
        commands.setMuted([const CachedChatId('a')], const ChatMute.off());
        expect(shown(data, 'a')!.muted, isFalse);
        await settled();
      });

      test('archive and back', () async {
        final (:commands, :data) = await create([chat('a')]);
        commands.setArchived([const CachedChatId('a')], archived: true);
        expect(shown(data, 'a')!.folder, ChatFolder.archive);
        expect(data.chatsIn(ChatFolder.main), isEmpty);
        commands.setArchived([const CachedChatId('a')], archived: false);
        expect(shown(data, 'a')!.folder, ChatFolder.main);
        await settled();
      });

      test('delete: gone at once; undo brings it back', () async {
        final (:commands, :data) = await create([chat('a')]);
        final deletion = commands.deleteChat(
          const CachedChatId('a'),
          ChatDeletion.forMe,
        );
        expect(shown(data, 'a'), isNull);
        deletion.undo();
        expect(shown(data, 'a'), isNotNull);
        deletion.commit();
        expect(shown(data, 'a'), isNotNull, reason: 'undone first');
        await settled();
      });

      test('delete committed: stays gone', () async {
        final (:commands, :data) = await create([chat('a'), chat('b')]);
        commands.deleteChat(const CachedChatId('a'), ChatDeletion.leave)
          ..commit()
          ..undo();
        expect(shown(data, 'a'), isNull);
        await settled();
        expect(shown(data, 'a'), isNull);
        expect(shown(data, 'b'), isNotNull);
      });

      test('a chat the list does not hold is skipped', () async {
        final (:commands, :data) = await create([chat('a')]);
        expect(
          commands.markRead([const CachedChatId('ghost')]),
          const ChatListCommandResult.done(),
        );
        expect(data.chats, hasLength(1));
      });
    });
  }
}
