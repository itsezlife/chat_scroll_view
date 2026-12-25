/// The chat list's processes, with no widget.
///
/// **Seam:** `ChatListSession` over `ChatListDependencies` and
/// `ChatListNavigation`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_outcome.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/chat_list_rig.dart';

void main() {
  const chat = ChatListRig.chat;
  const id = ChatListRig.id;

  group('a chat asked for from outside', () {
    test('opens over the list, read of its unread mark', () async {
      final rig = await ChatListRig.create(
        chats: [chat(1, markedUnread: true)],
      );
      final session = await rig.open();
      session.followOpens();

      rig.opens.request(id(1));

      expect(rig.navigation.asked, ['return', 'open chat.1']);
      expect(session.data.chatOf(id(1))!.markedUnread, isFalse);
    });

    test('asked for before the list follows, opens once it does', () async {
      final rig = await ChatListRig.create(chats: [chat(1)]);
      rig.opens.request(id(1));
      final session = await rig.open();
      expect(rig.navigation.asked, isEmpty);

      session.followOpens();
      expect(rig.navigation.asked, ['return', 'open chat.1']);
    });

    test('not listed yet, waits for the read in flight', () async {
      final rig = await ChatListRig.create();
      rig.source.putChat(chat(1));
      rig.opens.request(id(1));
      final session = rig.start()..followOpens();
      expect(rig.navigation.asked, isEmpty);

      await pumpEventQueue();
      expect(session.data.chatOf(id(1)), isNotNull);
      expect(rig.navigation.asked, ['return', 'open chat.1']);
    });

    test('unknown to the server, only returns to the list', () async {
      final rig = await ChatListRig.create(chats: [chat(1)]);
      (await rig.open()).followOpens();

      rig.opens.request(id(9));
      await pumpEventQueue();
      expect(rig.navigation.asked, ['return']);
    });

    test('is forgotten when the user opens another meanwhile', () async {
      final rig = await ChatListRig.create();
      rig.source
        ..putChat(chat(1))
        ..putChat(chat(2));
      rig.opens.request(id(1));
      rig.start()
        ..followOpens()
        ..opened(id(2));

      await pumpEventQueue();
      expect(rig.navigation.asked, isEmpty);
    });

    test('is the main list\'s to open, not the archive page\'s', () async {
      final rig = await ChatListRig.create(
        chats: [chat(1, folder: ChatFolder.archive)],
      );
      (await rig.open(ChatFolder.archive)).followOpens();
      rig.opens.request(id(1));
      expect(rig.navigation.asked, isEmpty);
    });
  });

  group('the archive\'s help', () {
    test('is due once on the device', () async {
      final rig = await ChatListRig.create(
        chats: [chat(1, folder: ChatFolder.archive)],
      );
      final session = await rig.open(ChatFolder.archive);
      expect(session.takeArchiveHelp(), isTrue);
      expect(session.takeArchiveHelp(), isFalse);
      expect(rig.dependencies.archiveHelpShown.value.value, isTrue);
    });

    test('is not due over an empty archive, nor on the main list', () async {
      final empty = await ChatListRig.create(chats: [chat(1)]);
      expect((await empty.open(ChatFolder.archive)).takeArchiveHelp(), isFalse);
      final main = await ChatListRig.create(
        chats: [chat(1, folder: ChatFolder.archive)],
      );
      expect((await main.open()).takeArchiveHelp(), isFalse);
      for (final rig in [empty, main]) {
        expect(rig.dependencies.archiveHelpShown.value.value, isFalse);
      }
    });
  });

  group('unsent messages', () {
    test(
      'show as the top message; one sent stays, one cancelled goes',
      () async {
        final rig = await ChatListRig.create(chats: [chat(1), chat(2)]);
        final session = await rig.open();
        int top(int n) => session.data.chatOf(id(n))!.topMessage!.id;

        final unsent = ChatListRig.top(1 << 40, outgoing: true);
        rig.tops.value = {id(1): unsent, id(2): unsent};
        expect([top(1), top(2)], [1 << 40, 1 << 40]);

        rig.sent.add(id(1));
        rig.tops.value = {};
        expect([top(1), top(2)], [1 << 40, 10]);
      },
    );

    test('there before the list are shown by it', () async {
      final rig = await ChatListRig.create(chats: [chat(1)]);
      rig.tops.value = {id(1): ChatListRig.top(1 << 40, outgoing: true)};
      final session = await rig.open();
      expect(session.data.chatOf(id(1))!.topMessage!.id, 1 << 40);
    });
  });

  group('the archive page', () {
    List<ChatSummary> archived(int count) => [
      for (var n = 1; n <= count; n++) chat(n, folder: ChatFolder.archive),
    ];

    test(
      'opens from the main list, whose Undo answers for its close',
      () async {
        final rig = await ChatListRig.create(chats: [chat(1), chat(2)]);
        final session = await rig.open();
        rig.navigation.archiveAnswer = {id(1), id(2)};

        session.controller.openArchive();
        await pumpEventQueue();

        expect(rig.navigation.asked, ['archive']);
        final done = rig.outcomes.single as ChatListOutcome$Done;
        final notice = done.notice as ChatListNotice$Archived;
        expect((notice.count, notice.archived), (2, false));
        done.undo!.onUndo();
        expect(session.data.chatsIn(ChatFolder.archive), hasLength(2));
      },
    );

    test('left by its back says nothing', () async {
      final rig = await ChatListRig.create(chats: [chat(1)]);
      final session = await rig.open();
      session.controller.openArchive();
      await pumpEventQueue();
      expect(rig.outcomes, isEmpty);
    });

    test('closes once the user has emptied it, naming every chat they took '
        'out', () async {
      final rig = await ChatListRig.create(chats: archived(2));
      final session = await rig.open(ChatFolder.archive);

      expect(session.unarchive({id(1)}), isFalse);
      expect(rig.navigation.asked, isEmpty);
      expect(session.unarchive({id(2)}), isTrue);
      expect(session.unarchive({id(2)}), isTrue);
      await pumpEventQueue();
      expect(rig.navigation.asked, ['close chat.1 chat.2']);
    });

    test('emptied by another device, stays', () async {
      final rig = await ChatListRig.create(chats: archived(1));
      final session = await rig.open(ChatFolder.archive);
      rig.engine.launched();
      await pumpEventQueue();
      rig.source.append([SyncUpdate.chatSummary(chat(1))]);
      await pumpEventQueue();
      expect(session.data.chatsIn(ChatFolder.archive), isEmpty);
      expect(rig.navigation.asked, isEmpty);
    });
  });

  group('the archive row', () {
    test('hidden, then pinned back: kept on the device and noticed', () async {
      final rig = await ChatListRig.create(
        chats: [
          chat(1),
          chat(2, folder: ChatFolder.archive),
        ],
      );
      final session = await rig.open();

      session.controller.hideArchive();
      expect(rig.dependencies.archiveHidden.value.value, isTrue);
      session.controller.pinArchive();
      expect(rig.dependencies.archiveHidden.value.value, isFalse);
      expect(
        [
          for (final outcome in rig.outcomes)
            ((outcome as ChatListOutcome$Done).notice
                    as ChatListNotice$ArchiveRow)
                .hidden,
        ],
        [true, false],
      );
    });

    test('starts as the device kept it', () async {
      final rig = await ChatListRig.create(
        chats: [chat(1)],
        archiveHidden: true,
      );
      expect((await rig.open()).archiveRow, ChatListArchiveRow.hidden);
      expect(
        (await rig.open(ChatFolder.archive)).archiveRow,
        ChatListArchiveRow.pinned,
      );
    });
  });

  test('a folder change the server did not take goes back and is told, '
      'unless a page over the list tells it', () async {
    final rig = await ChatListRig.create(chats: [chat(1)]);
    final session = await rig.open();
    rig.server.outcome = const AccountCommandOutcome.refused('forbidden');
    final work = ChatFilter(id: const ChatFilterId(4), title: 'Work');

    session.commands.saveFilter(work);
    expect(session.hasFolders, isTrue);
    await pumpEventQueue();
    expect(session.hasFolders, isFalse);
    expect(
      (rig.outcomes.single as ChatListOutcome$Denied).denial,
      ChatListDenial.foldersNotChanged,
    );

    var told = 0;
    session.filterWrites.addNotTakenListener((_) => told++);
    session.commands.saveFilter(work);
    await pumpEventQueue();
    expect((told, rig.outcomes.length), (1, 1));
  });

  test('a new swipe action reaches the pages', () async {
    final rig = await ChatListRig.create(chats: [chat(1)]);
    final session = await rig.open();
    var changes = 0;
    session.addChangeListener(() => changes++);
    await rig.dependencies.swipeAction.set(ChatSwipeAction.mute);
    expect(session.controller.swipeAction, ChatSwipeAction.mute);
    expect(changes, 1);
  });

  test(
    'only the main list settles the changes, until it is disposed',
    () async {
      final rig = await ChatListRig.create(chats: [chat(1)]);
      final main = await rig.open();
      final archive = await rig.open(ChatFolder.archive);
      expect(rig.settledListeners, 1);
      archive.dispose();
      expect(rig.settledListeners, 1);
      main.dispose();
      expect(rig.settledListeners, 0);
    },
  );

  test('disposed, it follows and tells nothing, twice over', () async {
    final rig = await ChatListRig.create(chats: [chat(1)]);
    final session = await rig.open();
    rig.engine.launched();
    await pumpEventQueue();
    var changes = 0;
    session
      ..addChangeListener(() => changes++)
      ..followOpens()
      ..dispose()
      ..dispose();

    rig.opens.request(id(1));
    rig.tops.value = {id(1): ChatListRig.top(1 << 40)};
    await rig.dependencies.swipeAction.set(ChatSwipeAction.mute);
    rig.source.append([SyncUpdate.chatSummary(chat(2))]);
    await pumpEventQueue();

    expect(changes, 0);
    expect(rig.navigation.asked, isEmpty);
    expect(rig.local.outgoingOf(id(1)), isNull);
  });
}
