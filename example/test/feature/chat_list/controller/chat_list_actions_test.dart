/// What each command of the chat list comes to, and that a burst of taps
/// runs it once.
///
/// **Seam:** `ChatListActions` of a `ChatListSession`.
library;

import 'package:chat_outbox/chat_outbox.dart' show PendingActionKind;
import 'package:chat_scroll_view/chat_scroll_view.dart' hide ChatListActions;
import 'package:chat_scroll_view_example/src/feature/chat_list/controller/chat_list_session.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_outcome.dart';
import 'package:chat_ui/chat_ui.dart' show ChatPreviewAction;
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/chat_list_rig.dart';

void main() {
  const chat = ChatListRig.chat;
  const id = ChatListRig.id;
  final quiet = isA<ChatListOutcome$Quiet>();

  Matcher refused(ChatListRefusal refusal) => isA<ChatListOutcome$Refused>()
      .having((it) => it.refusal, 'refusal', refusal);

  Matcher done(Matcher notice, {bool undo = false}) =>
      isA<ChatListOutcome$Done>()
          .having((it) => it.notice, 'notice', notice)
          .having((it) => it.undo, 'undo', undo ? isNotNull : isNull);

  Matcher archived(int count, {required bool archived}) =>
      isA<ChatListNotice$Archived>()
          .having((it) => it.count, 'count', count)
          .having((it) => it.archived, 'archived', archived);

  Matcher muted({required bool off}) => isA<ChatListNotice$Muted>().having(
    (it) => it.mute.until == null,
    'off',
    off,
  );

  late ChatListRig rig;
  late ChatListSession session;

  Future<void> open(
    List<ChatSummary> chats, {
    List<ChatFilter> folders = const [],
    ChatFolder folder = ChatFolder.main,
    bool archiveHidden = false,
    bool archiveHintShown = true,
  }) async {
    rig = await ChatListRig.create(
      chats: chats,
      folders: folders,
      archiveHidden: archiveHidden,
      archiveHintShown: archiveHintShown,
    );
    session = await rig.open(folder);
  }

  ChatSummary shown(int n) => session.data.chatOf(id(n))!;

  void select(List<int> chats) {
    for (final n in chats) {
      session.controller.toggle(id(n));
    }
    expect(session.controller.selected, hasLength(chats.length));
  }

  // Runs [command] twice in one frame, as a burst of taps does: the second
  // is quiet and writes nothing. Answers the first's outcome.
  Future<ChatListOutcome> burst(ChatListOutcome Function() command) async {
    final outcome = command();
    await pumpEventQueue();
    final writes = rig.written.length;
    expect(command(), quiet, reason: 'the second tap');
    await pumpEventQueue();
    expect(rig.written, hasLength(writes), reason: 'the second tap wrote');
    return outcome;
  }

  ChatListOutcome swipe(ChatSwipeForm form, [int? n = 1]) =>
      session.actions.swipe(
        ChatListSwipeState(
          chat: n == null ? null : id(n),
          offer: ChatSwipeOffer(form, ChatSwipeCommit.springBack),
          phase: ChatListSwipePhase.idle,
        ),
      );

  group('the selection', () {
    test('pin: quiet, the rows show it, the selection ends', () async {
      await open([chat(1), chat(2)]);
      select([1, 2]);
      expect(await burst(session.actions.pinSelected), quiet);
      expect([
        shown(1).pinnedRank,
        shown(2).pinnedRank,
      ], everyElement(isNotNull));
      expect(rig.written, [
        PendingActionKind.pinChat,
        PendingActionKind.pinChat,
      ]);
      expect(session.controller.selecting, isFalse);
    });

    test('pin past the limit: denied, nothing changes and the selection '
        'stays', () async {
      await open([for (var n = 1; n <= 5; n++) chat(n, pinned: n), chat(6)]);
      select([6]);
      for (var tap = 0; tap < 2; tap++) {
        expect(
          session.actions.pinSelected(),
          refused(ChatListRefusal.pinLimit),
        );
      }
      expect(shown(6).pinnedRank, isNull);
      expect(session.controller.selected, {id(6)});
      expect(rig.written, isEmpty);
    });

    test('mute one: asks for how long, then says so', () async {
      await open([chat(1)]);
      select([1]);
      expect(
        session.actions.muteSelected(),
        isA<ChatListOutcome$AsksMute>().having((it) => it.chats, 'chats', {
          id(1),
        }),
      );
      expect(shown(1).muted, isFalse);
      expect(session.controller.selecting, isTrue);

      final answer = ChatMute.until(
        DateTime.now().add(const Duration(hours: 8)),
      );
      expect(
        await burst(() => session.actions.mute({id(1)}, answer)),
        done(muted(off: false)),
      );
      expect(shown(1).muted, isTrue);
      expect(session.controller.selecting, isFalse);
    });

    test('mute several: for good at once', () async {
      await open([chat(1), chat(2)]);
      select([1, 2]);
      expect(
        await burst(session.actions.muteSelected),
        done(
          isA<ChatListNotice$Muted>().having(
            (it) => it.mute.isForever,
            'forever',
            isTrue,
          ),
        ),
      );
      expect([shown(1).muted, shown(2).muted], [true, true]);
    });

    test('unmute: at once', () async {
      await open([chat(1, muted: true)]);
      select([1]);
      expect(await burst(session.actions.muteSelected), done(muted(off: true)));
      expect(shown(1).muted, isFalse);
    });

    test('delete: asks; answered, gone with an Undo, sent once the Undo has '
        'gone', () async {
      await open([chat(1), chat(2, kind: ChatKind.group), chat(3)]);
      select([1, 2]);
      final asked =
          session.actions.deleteSelected() as ChatListOutcome$AsksDelete;
      expect([for (final chat in asked.chats) chat.chat], [id(1), id(2)]);
      expect(session.data.chats, hasLength(3));

      final outcome = await burst(
        () => session.actions.delete({
          asked.chats.first: ChatDeletion.forMe,
          asked.chats.last: ChatDeletion.leave,
        }),
      );
      expect(
        outcome,
        done(
          isA<ChatListNotice$Deleted>().having((it) => it.kinds, 'kinds', [
            ChatKind.direct,
            ChatKind.group,
          ]),
          undo: true,
        ),
      );
      expect(session.data.chats, hasLength(1));
      expect(session.controller.selecting, isFalse);
      expect(rig.written, isEmpty);

      final undo = (outcome as ChatListOutcome$Done).undo!;
      undo.onCommit!();
      undo.onCommit!();
      await pumpEventQueue();
      expect(rig.written, [
        PendingActionKind.deleteChat,
        PendingActionKind.deleteChat,
      ]);
    });

    test('delete undone: back, nothing sent', () async {
      await open([chat(1)]);
      final outcome =
          session.actions.delete({shown(1): ChatDeletion.forMe})
              as ChatListOutcome$Done;
      outcome.undo!.onUndo();
      outcome.undo!.onCommit!();
      await pumpEventQueue();
      expect(session.data.chats, hasLength(1));
      expect(rig.written, isEmpty);
    });

    test('archive: done, with an Undo that brings them back', () async {
      await open([chat(1), chat(2)]);
      select([1, 2]);
      final outcome = await burst(session.actions.archiveSelected);
      expect(outcome, done(archived(2, archived: true), undo: true));
      expect(session.data.chatsIn(ChatFolder.archive), hasLength(2));
      (outcome as ChatListOutcome$Done).undo!.onUndo();
      expect(session.data.chatsIn(ChatFolder.archive), isEmpty);
    });

    test('mark: read, then unread', () async {
      await open([chat(1, unread: 3)]);
      select([1]);
      expect(await burst(session.actions.markSelected), quiet);
      expect(shown(1).unreadCount, 0);
      select([1]);
      expect(await burst(session.actions.markSelected), quiet);
      expect(shown(1).markedUnread, isTrue);
    });

    test('add to a folder: done, or denied by its limit', () async {
      final work = ChatFilter(id: const ChatFilterId(4), title: 'Work');
      final full = ChatFilter(
        id: const ChatFilterId(5),
        title: 'Full',
        always: [for (var n = 100; n < 200; n++) id(n)],
      );
      await open([chat(1)], folders: [work, full]);
      select([1]);
      expect(
        await burst(() => session.actions.addSelectedTo(work)),
        done(
          isA<ChatListNotice$AddedToFolder>()
              .having((it) => it.count, 'count', 1)
              .having((it) => it.title, 'title', 'Work'),
        ),
      );
      expect(session.data.filters.byId(work.id)!.always, {id(1)});
      select([1]);
      expect(
        await burst(() => session.actions.addSelectedTo(full)),
        refused(ChatListRefusal.folderChatLimit),
      );
    });
  });

  group('the first archive on the device', () {
    test('tells how the row hides, once, without an Undo', () async {
      await open([chat(1), chat(2)], archiveHintShown: false);
      expect(
        await burst(() => swipe(ChatSwipeForm.archive)),
        done(
          isA<ChatListNotice$FirstArchived>().having(
            (it) => it.count,
            'count',
            1,
          ),
        ),
      );
      expect(rig.dependencies.stores.archiveHintShown.value.value, isTrue);
      expect(
        swipe(ChatSwipeForm.archive, 2),
        done(archived(1, archived: true), undo: true),
      );
    });

    test('says nothing of it while the row is hidden already', () async {
      await open([chat(1)], archiveHintShown: false, archiveHidden: true);
      expect(
        swipe(ChatSwipeForm.archive),
        done(archived(1, archived: true), undo: true),
      );
      expect(rig.dependencies.stores.archiveHintShown.value.value, isFalse);
    });
  });

  group('a swipe', () {
    test('archives', () async {
      await open([chat(1)]);
      expect(
        await burst(() => swipe(ChatSwipeForm.archive)),
        done(archived(1, archived: true), undo: true),
      );
    });

    test('pins and unpins quietly', () async {
      await open([chat(1)]);
      expect(await burst(() => swipe(ChatSwipeForm.pin)), quiet);
      expect(shown(1).pinnedRank, isNotNull);
      expect(await burst(() => swipe(ChatSwipeForm.unpin)), quiet);
      expect(shown(1).pinnedRank, isNull);
    });

    test('pin past the limit is denied', () async {
      await open([for (var n = 1; n <= 5; n++) chat(n, pinned: n), chat(6)]);
      expect(swipe(ChatSwipeForm.pin, 6), refused(ChatListRefusal.pinLimit));
    });

    test('reads and marks unread quietly', () async {
      await open([chat(1, unread: 2)]);
      expect(await burst(() => swipe(ChatSwipeForm.read)), quiet);
      expect(shown(1).unreadCount, 0);
      expect(await burst(() => swipe(ChatSwipeForm.unread)), quiet);
      expect(shown(1).markedUnread, isTrue);
    });

    test('mutes for good and unmutes', () async {
      await open([chat(1)]);
      expect(
        await burst(() => swipe(ChatSwipeForm.mute)),
        done(muted(off: false)),
      );
      expect(
        await burst(() => swipe(ChatSwipeForm.unmute)),
        done(muted(off: true)),
      );
    });

    test('delete asks', () async {
      await open([chat(1)]);
      expect(swipe(ChatSwipeForm.delete), isA<ChatListOutcome$AsksDelete>());
      expect(session.data.chats, hasLength(1));
    });

    test('of the archive row, or of a chat gone, is quiet', () async {
      await open([chat(1)]);
      expect(swipe(ChatSwipeForm.hideArchive, null), quiet);
      expect(swipe(ChatSwipeForm.delete, 9), quiet);
    });

    test('that empties the archive page closes it, and says nothing '
        'there', () async {
      await open([
        chat(1, folder: ChatFolder.archive),
      ], folder: ChatFolder.archive);
      expect(await burst(() => swipe(ChatSwipeForm.unarchive)), quiet);
      expect(rig.navigation.asked, ['close chat.1']);
    });

    test('that leaves chats on the archive page is noticed there', () async {
      await open([
        for (final n in [1, 2]) chat(n, folder: ChatFolder.archive),
      ], folder: ChatFolder.archive);
      expect(
        await burst(() => swipe(ChatSwipeForm.unarchive)),
        done(archived(1, archived: false), undo: true),
      );
      expect(rig.navigation.asked, isEmpty);
    });
  });

  group('the preview\'s menu', () {
    Future<ChatListOutcome> run(ChatPreviewAction action) {
      final summary = shown(1);
      return burst(() => session.actions.preview(summary, action));
    }

    Matcher pinned({required bool pinned}) => done(
      isA<ChatListNotice$Pinned>().having((it) => it.pinned, 'pinned', pinned),
    );

    test('says what the list may not show: pin, mute, archive', () async {
      await open([chat(1)]);
      expect(await run(ChatPreviewAction.pin), pinned(pinned: true));
      expect(await run(ChatPreviewAction.unpin), pinned(pinned: false));
      expect(await run(ChatPreviewAction.mute), done(muted(off: false)));
      expect(await run(ChatPreviewAction.unmute), done(muted(off: true)));
      expect(
        await run(ChatPreviewAction.archive),
        done(archived(1, archived: true), undo: true),
      );
      expect(
        await run(ChatPreviewAction.unarchive),
        done(archived(1, archived: false), undo: true),
      );
    });

    test('reads and marks unread quietly, and asks to delete', () async {
      await open([chat(1, unread: 1)]);
      expect(await run(ChatPreviewAction.markRead), quiet);
      expect(await run(ChatPreviewAction.markUnread), quiet);
      expect(
        session.actions.preview(shown(1), ChatPreviewAction.delete),
        isA<ChatListOutcome$AsksDelete>(),
      );
    });

    test('pins in the folder shown, not on the main list', () async {
      final all = ChatFilter(
        id: const ChatFilterId(4),
        title: 'All',
        always: [id(1)],
      );
      await open([chat(1)], folders: [all]);
      session.pages.select(ChatListScope.filter(all.id));
      expect(await run(ChatPreviewAction.pin), pinned(pinned: true));
      expect(session.data.filters.byId(all.id)!.pinned, [id(1)]);
      expect(shown(1).pinnedRank, isNull);
    });

    test('pin past the limit is denied', () async {
      await open([for (var n = 2; n <= 6; n++) chat(n, pinned: n), chat(1)]);
      expect(
        session.actions.preview(shown(1), ChatPreviewAction.pin),
        refused(ChatListRefusal.pinLimit),
      );
    });
  });

  group('a folder tab\'s menu', () {
    test('mutes and unmutes all', () async {
      await open([chat(1), chat(2)]);
      final chats = {shown(1), shown(2)};
      expect(
        await burst(() => session.actions.muteAll(chats, muted: true)),
        done(muted(off: false)),
      );
      expect(
        await burst(() => session.actions.muteAll(chats, muted: false)),
        done(muted(off: true)),
      );
    });

    test('reads every unread chat', () async {
      await open([chat(1, unread: 2), chat(2, markedUnread: true), chat(3)]);
      expect(
        await burst(() => session.actions.markAllRead(ChatListScope.main)),
        quiet,
      );
      expect([shown(1).unreadCount, shown(2).markedUnread], [0, false]);
    });
  });

  test('the offered forms are the selection\'s', () async {
    await open([chat(1, muted: true, unread: 1)]);
    select([1]);
    final actions = session.actions;
    expect(
      (actions.offered.mute, actions.offered.markRead, actions.offered.pin),
      (false, true, true),
    );
  });
}
