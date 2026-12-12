import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

ChatSummary _chat(
  String id, {
  String? title,
  int unread = 0,
  int mentions = 0,
  bool marked = false,
  bool muted = false,
  DateTime? date,
}) => ChatSummary(
  chat: CachedChatId(id),
  title: title ?? id,
  unreadCount: unread,
  unreadMentions: mentions,
  markedUnread: marked,
  muted: muted,
  folder: ChatFolder.archive,
  topMessage: switch (date) {
    final date? => ChatTopMessage(
      id: 1,
      sender: '',
      date: date,
      preview: const MessagePreview(),
      outgoing: false,
    ),
    null => null,
  },
);

Duration _ms(int ms) => Duration(milliseconds: ms);

void main() {
  group('ChatListArchiveSummary', () {
    test('counts unread chats, not messages; muted and marked count', () {
      final summary = ChatListArchiveSummary.of([
        _chat('a', unread: 12),
        _chat('b', unread: 3, muted: true),
        _chat('c', marked: true),
        _chat('d'),
      ]);
      expect(summary.unreadChats, 3);
      expect(summary.unread, {
        const CachedChatId('a'),
        const CachedChatId('b'),
        const CachedChatId('c'),
      });
      expect(summary.hasUnread, isTrue);
    });

    // Rule table: unread chats × chats with a mention → mention style.
    for (final (name, chats, style) in [
      ('nothing unread', [_chat('a')], false),
      ('unread, no mention', [_chat('a', unread: 1)], false),
      (
        'some unread chats mention',
        [_chat('a', unread: 1, mentions: 1), _chat('b', unread: 1)],
        false,
      ),
      (
        'every unread chat mentions',
        [_chat('a', unread: 2, mentions: 1), _chat('b')],
        true,
      ),
    ]) {
      test('mention style: $name', () {
        expect(ChatListArchiveSummary.of(chats).mentionStyle, style);
      });
    }

    test('titles in order, unread bold, one line', () {
      final summary = ChatListArchiveSummary.of([
        _chat('a', title: 'Ada\nLovelace', unread: 1),
        _chat('b', title: 'Grace', marked: true),
        _chat('c', title: 'Perf'),
      ]);
      expect(summary.titles, const [
        ChatListArchiveTitle('Ada Lovelace', unread: true),
        // Marked unread is counted, but only unread messages are bold.
        ChatListArchiveTitle('Grace', unread: false),
        ChatListArchiveTitle('Perf', unread: false),
      ]);
      expect(summary.line, 'Ada Lovelace, Grace, Perf');
    });

    test('titles stop once the line passes 150 characters', () {
      final chats = [
        for (var i = 0; i < 40; i++) _chat('$i', title: 'Chat ${'x' * 10}'),
      ];
      final summary = ChatListArchiveSummary.of(chats);
      // 15 characters a title, 2 between: the 9th passes 150 (151).
      expect(summary.titles, hasLength(9));
      expect(summary.line.length, greaterThan(150));
      expect(summary.line.length - 17, lessThanOrEqualTo(150));
    });

    test('the newest top message, never a date of its own', () {
      final summary = ChatListArchiveSummary.of([
        _chat('a', date: DateTime.utc(2026, 1, 2)),
        _chat('b', date: DateTime.utc(2026, 3, 4)),
        _chat('c'),
      ]);
      expect(summary.newest, DateTime.utc(2026, 3, 4));
      expect(ChatListArchiveSummary.of(const []).newest, isNull);
    });

    test('equal for equal chats', () {
      List<ChatSummary> chats() => [_chat('a', unread: 1), _chat('b')];
      expect(
        ChatListArchiveSummary.of(chats()),
        ChatListArchiveSummary.of(chats()),
      );
    });
  });

  group('ArchivePullPolicy', () {
    test('Android arms at 0.85 of the row, iOS at 40 points', () {
      expect(ArchivePullPolicy.$Android.armAt(70), closeTo(59.5, 1e-9));
      expect(ArchivePullPolicy.$IOS.armAt(70), 40);
    });

    // Platform × web × input × width → preset.
    for (final (platform, web, touch, compact, expected) in [
      (TargetPlatform.android, false, true, true, ArchivePullPolicy.$Android),
      (TargetPlatform.iOS, false, true, true, ArchivePullPolicy.$IOS),
      (TargetPlatform.macOS, false, false, false, ArchivePullPolicy.none),
      (TargetPlatform.windows, false, false, false, ArchivePullPolicy.none),
      (TargetPlatform.linux, false, false, false, ArchivePullPolicy.none),
      // The web goes by the live input and width, never the desktop's.
      (TargetPlatform.macOS, true, true, true, ArchivePullPolicy.$Android),
      (TargetPlatform.macOS, true, false, true, ArchivePullPolicy.$Web),
      (TargetPlatform.android, true, true, false, ArchivePullPolicy.$Web),
    ]) {
      test('$platform web $web touch $touch compact $compact', () {
        expect(
          ArchivePullPolicy.forPlatform(
            platform,
            isWeb: web,
            touch: touch,
            compact: compact,
          ),
          expected,
        );
      });
    }
  });

  group('ChatListArchivePull', () {
    const extent = 70.0;

    test('the list resists the finger over the row, less as it shows', () {
      final pull = ChatListArchivePull();
      expect(pull.followOf(0, extent), closeTo(0.45, 1e-9));
      expect(pull.followOf(extent / 2, extent), closeTo(0.325, 1e-9));
      expect(pull.followOf(extent, extent), closeTo(0.2, 1e-9));
      // Past the row: a band of 72, its share falling to none.
      expect(pull.followOf(extent + 36, extent), closeTo(0.1, 1e-9));
      expect(pull.followOf(extent + 100, extent), 0);
      // iOS leaves past the row to the platform.
      final ios = ChatListArchivePull(policy: ArchivePullPolicy.$IOS);
      expect(ios.followOf(10, extent), closeTo(0.52, 1e-9));
      expect(ios.followOf(extent + 10, extent), 1);
    });

    // State × trigger → state, feel, outcome (Android).
    test('arms past the line only once the row has shown over 220 ms', () {
      final pull = ChatListArchivePull();
      expect(pull.move(2, extent, at: _ms(0)), isNull);
      expect(pull.pulling, isTrue);
      expect(pull.move(30, extent, at: _ms(50)), isNull);
      expect(pull.move(60, extent, at: _ms(100)), isNull);
      expect(pull.armed, isFalse);
      // The clock started at 4 into the row (t = 50).
      expect(pull.move(62, extent, at: _ms(270)), isNull);
      expect(pull.move(62, extent, at: _ms(271)), ArchivePullFeel.armed);
      expect(pull.armed, isTrue);
      expect(pull.move(65, extent, at: _ms(400)), isNull);
    });

    test('back over the line disarms, felt; the clock runs on', () {
      final pull = ChatListArchivePull()
        ..move(10, extent, at: _ms(0))
        ..move(65, extent, at: _ms(300));
      expect(pull.armed, isTrue);
      expect(pull.move(40, extent, at: _ms(320)), ArchivePullFeel.disarmed);
      expect(pull.armed, isFalse);
      // Past the line again: the clock is long over, armed at once.
      expect(pull.move(65, extent, at: _ms(330)), ArchivePullFeel.armed);
    });

    test('under 4 into the row the clock stops', () {
      final pull = ChatListArchivePull()
        ..move(10, extent, at: _ms(0))
        ..move(2, extent, at: _ms(100));
      expect(pull.move(65, extent, at: _ms(250)), isNull);
      expect(pull.move(65, extent, at: _ms(470)), isNull);
      expect(pull.move(65, extent, at: _ms(471)), ArchivePullFeel.armed);
    });

    test('out of the row ends the pull, disarm felt when armed', () {
      final pull = ChatListArchivePull()
        ..move(10, extent, at: _ms(0))
        ..move(65, extent, at: _ms(300));
      expect(pull.move(0, extent, at: _ms(310)), ArchivePullFeel.disarmed);
      expect(pull.pulling, isFalse);
      expect(pull.move(0, extent, at: _ms(320)), isNull);
    });

    test('release armed reveals; short or early conceals', () {
      final armed = ChatListArchivePull()
        ..move(10, extent, at: _ms(0))
        ..move(65, extent, at: _ms(300));
      expect(armed.release(at: _ms(310)), ArchivePullOutcome.reveal);
      expect(armed.pulling, isFalse);

      final short = ChatListArchivePull()..move(40, extent, at: _ms(0));
      expect(short.release(at: _ms(900)), ArchivePullOutcome.conceal);

      final early = ChatListArchivePull()
        ..move(10, extent, at: _ms(0))
        ..move(65, extent, at: _ms(50));
      expect(early.release(at: _ms(100)), ArchivePullOutcome.conceal);
    });

    test('release past the line, held long enough by then, reveals', () {
      final pull = ChatListArchivePull()
        ..move(10, extent, at: _ms(0))
        ..move(65, extent, at: _ms(100));
      expect(pull.armed, isFalse);
      expect(pull.release(at: _ms(400)), ArchivePullOutcome.reveal);
    });

    test('a quick pull: under 200 ms by the release conceals, at 200 '
        'reveals', () {
      final quick = ChatListArchivePull()
        ..move(10, extent, at: _ms(0))
        ..move(80, extent, at: _ms(120));
      expect(quick.release(at: _ms(199)), ArchivePullOutcome.conceal);
      expect(quick.held, _ms(199));

      final enough = ChatListArchivePull()
        ..move(10, extent, at: _ms(0))
        ..move(80, extent, at: _ms(120));
      expect(enough.armed, isFalse);
      expect(enough.release(at: _ms(200)), ArchivePullOutcome.reveal);
      expect(enough.held, _ms(200));
    });

    test('quick pulls one after another: the clock runs on while the row '
        'is in view', () {
      final pull = ChatListArchivePull()
        ..move(10, extent, at: _ms(0))
        ..move(80, extent, at: _ms(100));
      expect(pull.release(at: _ms(120)), ArchivePullOutcome.conceal);
      // The row on its way back, still in view.
      pull.drift(30);
      // Caught again: the first pull's time counts.
      expect(pull.move(80, extent, at: _ms(240)), ArchivePullFeel.armed);
      expect(pull.release(at: _ms(250)), ArchivePullOutcome.reveal);
    });

    test('the row gone back under 4: the next pull starts its own clock', () {
      final pull = ChatListArchivePull()
        ..move(10, extent, at: _ms(0))
        ..move(80, extent, at: _ms(100));
      expect(pull.release(at: _ms(120)), ArchivePullOutcome.conceal);
      pull.drift(2);
      pull.move(80, extent, at: _ms(300));
      expect(pull.armed, isFalse);
      expect(pull.release(at: _ms(400)), ArchivePullOutcome.conceal);
    });

    test('iOS: 40 into the row reveals with no wait', () {
      final pull = ChatListArchivePull(policy: ArchivePullPolicy.$IOS);
      expect(pull.move(41, extent, at: _ms(0)), ArchivePullFeel.armed);
      expect(pull.release(at: _ms(1)), ArchivePullOutcome.reveal);
    });

    test('no pull under a policy without one', () {
      final pull = ChatListArchivePull(policy: ArchivePullPolicy.none);
      expect(pull.move(70, extent, at: _ms(0)), isNull);
      expect(pull.pulling, isFalse);
      expect(pull.release(at: _ms(500)), ArchivePullOutcome.conceal);
    });

    test('burst: a pull released twice reveals once', () {
      final pull = ChatListArchivePull()
        ..move(10, extent, at: _ms(0))
        ..move(65, extent, at: _ms(300));
      final outcomes = [pull.release(at: _ms(310)), pull.release(at: _ms(311))];
      expect(outcomes, [ArchivePullOutcome.reveal, ArchivePullOutcome.conceal]);
    });

    test('cancel feels nothing and reveals nothing', () {
      final pull = ChatListArchivePull()
        ..move(10, extent, at: _ms(0))
        ..move(65, extent, at: _ms(300))
        ..cancel();
      expect(pull.armed, isFalse);
      expect(pull.release(at: _ms(310)), ArchivePullOutcome.conceal);
      // The clock stopped with it.
      pull.move(80, extent, at: _ms(400));
      expect(pull.release(at: _ms(450)), ArchivePullOutcome.conceal);
    });
  });

  group('ChatListController archive row', () {
    // State × command → state, heard.
    for (final (from, command, to) in [
      (ChatListArchiveRow.pinned, 'hide', ChatListArchiveRow.hidden),
      (ChatListArchiveRow.pinned, 'pin', ChatListArchiveRow.pinned),
      (ChatListArchiveRow.pinned, 'reveal', ChatListArchiveRow.pinned),
      (ChatListArchiveRow.pinned, 'conceal', ChatListArchiveRow.pinned),
      (ChatListArchiveRow.hidden, 'hide', ChatListArchiveRow.hidden),
      (ChatListArchiveRow.hidden, 'pin', ChatListArchiveRow.pinned),
      (ChatListArchiveRow.hidden, 'reveal', ChatListArchiveRow.shown),
      (ChatListArchiveRow.hidden, 'conceal', ChatListArchiveRow.hidden),
      (ChatListArchiveRow.shown, 'hide', ChatListArchiveRow.hidden),
      (ChatListArchiveRow.shown, 'pin', ChatListArchiveRow.pinned),
      (ChatListArchiveRow.shown, 'reveal', ChatListArchiveRow.shown),
      (ChatListArchiveRow.shown, 'conceal', ChatListArchiveRow.hidden),
    ]) {
      test('$from × $command → $to', () {
        final controller = ChatListController(
          archiveHidden: from != ChatListArchiveRow.pinned,
        );
        if (from == ChatListArchiveRow.shown) controller.revealArchive();
        final heard = <ChatListArchiveRow>[];
        controller.addArchiveListener(heard.add);
        final changed = switch (command) {
          'hide' => controller.hideArchive(),
          'pin' => controller.pinArchive(),
          'reveal' => controller.revealArchive(),
          _ => controller.concealArchive(),
        };
        expect(controller.archiveRow, to);
        expect(changed, from != to);
        expect(heard, from == to ? isEmpty : [to]);
      });
    }

    test('hidden is kept as hidden, shown included', () {
      expect(ChatListArchiveRow.pinned.isHidden, isFalse);
      expect(ChatListArchiveRow.hidden.isHidden, isTrue);
      expect(ChatListArchiveRow.shown.isHidden, isTrue);
    });

    test('the archive row\'s committed swipe hides it, then pins it', () {
      final heard = <ChatListSwipeState>[];
      final controller = ChatListController(onSwipe: heard.add);
      expect(
        controller.startSwipe(
          null,
          ChatSwipeActionOf.archiveRow(
            action: ChatSwipeAction.archive,
            hidden: controller.archiveRow.isHidden,
          )!,
        ),
        isTrue,
      );
      controller.commitSwipe();
      expect(controller.archiveRow, ChatListArchiveRow.hidden);
      expect(heard, hasLength(1));
      controller
        ..reportSwipe(ChatListSwipePhase.settled)
        ..revealArchive()
        ..startSwipe(
          null,
          ChatSwipeActionOf.archiveRow(
            action: ChatSwipeAction.archive,
            hidden: controller.archiveRow.isHidden,
          )!,
        )
        ..commitSwipe();
      expect(controller.archiveRow, ChatListArchiveRow.pinned);
    });

    test('silent after dispose', () {
      final controller = ChatListController();
      final heard = <ChatListArchiveRow>[];
      controller
        ..addArchiveListener(heard.add)
        ..dispose();
      expect(controller.hideArchive(), isFalse);
      expect(heard, isEmpty);
    });
  });
}
