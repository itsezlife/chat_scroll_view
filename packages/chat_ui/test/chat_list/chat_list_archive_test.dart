import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

void main() {
  final strings = ChromeStringsPresets.english.chatList;

  // Twenty chats in the main list and three archived, one of them unread.
  List<ChatSummary> chats({int unreadArchived = 1, int mentions = 0}) => [
    for (var n = 1; n <= 20; n++) chat(n, ago: n),
    chat(
      30,
      title: 'Old news',
      folder: ChatFolder.archive,
      unread: unreadArchived > 0 ? 4 : 0,
      mentions: mentions,
    ),
    chat(
      31,
      title: 'Quiet',
      folder: ChatFolder.archive,
      ago: 40,
      unread: unreadArchived > 1 ? 7 : 0,
    ),
    chat(32, title: 'Later', folder: ChatFolder.archive, ago: 50),
  ];

  Future<ChatListRig> pumpList(
    WidgetTester tester, {
    List<ChatSummary>? cached,
    List<ChatSummary> server = const [],
    bool hidden = false,
    ArchivePullPolicy pull = ArchivePullPolicy.$Android,
    ValueChanged<Set<CachedChatId>>? onMarkRead,
    VoidCallback? onOpenArchive,
    EdgeInsets padding = EdgeInsets.zero,
    ValueChanged<double>? onScrolled,
    double collapseExtent = 0,
  }) async {
    final rig = await ChatListRig.create(
      cached: cached ?? chats(),
      server: server,
      onOpenArchive: onOpenArchive ?? () {},
    );
    addTearDown(rig.dispose);
    if (hidden) rig.controller.hideArchive();
    unawaited(rig.data.load());
    await tester.pumpWidget(
      _overlayHost(
        ChatListView(
          dataSource: rig.data,
          controller: rig.controller,
          now: () => chatListNow,
          archivePull: pull,
          onMarkArchiveRead: onMarkRead,
          padding: padding,
          onScrolled: onScrolled,
          collapseExtent: collapseExtent,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return rig;
  }

  Finder archiveTitle() =>
      find.text(strings.archivedChats, skipOffstage: false);

  Finder rowOf(int n) => find.byKey(ValueKey<Object>(chatId(n)));

  // The count's pill reading [text].
  Finder badge(String text) => find.byWidgetPredicate(
    (widget) => switch (widget) {
      ChromeCounterBadge(:final count, :final dot) =>
        ChromeCounterRoll.textOf(count, dot: dot) == text,
      _ => false,
    },
  );

  Color fillOf(WidgetTester tester, String text) =>
      tester.widget<ChromeCounterBadge>(badge(text)).fill;

  double extentOf(WidgetTester tester) => tester
      .getSize(find.byType(ChatListArchiveCell, skipOffstage: false))
      .height;

  double offsetOf(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

  // A finger pulling down from the list's middle by [steps] of [by],
  // [pause] between them, then held for [hold] with a last small move;
  // released.
  Future<void> pull(
    WidgetTester tester, {
    int steps = 20,
    double by = 15,
    Duration pause = const Duration(milliseconds: 16),
    Duration hold = Duration.zero,
  }) async {
    final finger = await tester.startGesture(const Offset(200, 300));
    for (var i = 0; i < steps; i++) {
      await finger.moveBy(Offset(0, by));
      await tester.pump(pause);
    }
    if (hold > Duration.zero) {
      await tester.pump(hold);
      await finger.moveBy(const Offset(0, 1));
      await tester.pump();
    }
    await finger.up();
  }

  group('the row', () {
    testWidgets('counts unread chats, grey, with no date; unread titles bold', (
      tester,
    ) async {
      await pumpList(tester, cached: chats(unreadArchived: 2));
      final cell = find.byType(ChatListArchiveCell);
      expect(cell, findsOneWidget);
      // Two unread chats (4 and 7 messages): the count is the chats'.
      expect(badge('2'), findsOneWidget);
      expect(fillOf(tester, '2'), ChatListTokens.android.badgeMuted);
      // No date in the row.
      final cellWidget = tester.widget<ChatListCell>(
        find.descendant(of: cell, matching: find.byType(ChatListCell)),
      );
      expect(cellWidget.date, isNull);
      expect(
        find.text('Old news, Quiet, Later', findRichText: true),
        findsOneWidget,
      );
      final line = tester.widget<Text>(
        find.descendant(of: cell, matching: find.byType(Text)).last,
      );
      final spans = (line.textSpan! as TextSpan).children!.cast<TextSpan>();
      expect(spans[0].style?.fontWeight, FontWeight.w500);
      expect(spans[1].style?.fontWeight, FontWeight.w500);
      expect(spans[2].style, isNull);
      expectChromeText(tester, within: cell);
    });

    testWidgets('every unread chat mentioning: the mention style', (
      tester,
    ) async {
      await pumpList(tester, cached: chats(mentions: 1));
      expect(fillOf(tester, '1'), ChatListTokens.android.badge);
    });
  });

  group('the menu', () {
    testWidgets('a long press: mark all as read and hide; hide hides it', (
      tester,
    ) async {
      Set<CachedChatId>? read;
      final rig = await pumpList(tester, onMarkRead: (chats) => read = chats);
      await tester.longPress(archiveTitle());
      await tester.pumpAndSettle();
      expect(find.text(strings.archive.markAllAsRead), findsOneWidget);
      expect(find.text(strings.archive.hide), findsOneWidget);
      expect(find.text(strings.archive.pin), findsNothing);

      await tester.tap(find.text(strings.archive.markAllAsRead));
      await tester.pumpAndSettle();
      expect(read, {chatId(30)});

      await tester.longPress(archiveTitle());
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings.archive.hide));
      await tester.pumpAndSettle();
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      // The list scrolled the row away.
      expect(offsetOf(tester), closeTo(extentOf(tester), 0.5));
    });

    testWidgets('nothing unread: no mark all as read; hidden: pin', (
      tester,
    ) async {
      final rig = await pumpList(
        tester,
        cached: chats(unreadArchived: 0),
        onMarkRead: (_) {},
        hidden: true,
      );
      // Pulled into view, as a pull would.
      rig.controller
        ..revealArchive()
        ..jumpTo(0);
      await tester.pump();
      await tester.longPress(archiveTitle());
      await tester.pumpAndSettle();
      expect(find.text(strings.archive.markAllAsRead), findsNothing);
      await tester.tap(find.text(strings.archive.pin));
      await tester.pumpAndSettle();
      expect(rig.controller.archiveRow, ChatListArchiveRow.pinned);
    });

    testWidgets('burst: long presses never stack menus', (tester) async {
      await pumpList(tester, onMarkRead: (_) {});
      for (var i = 0; i < 3; i++) {
        final finger = await tester.startGesture(
          tester.getCenter(archiveTitle()),
        );
        await tester.pump(const Duration(milliseconds: 600));
        await finger.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text(strings.archive.hide).evaluate().length, lessThan(2));
        if (i == 0) expect(find.text(strings.archive.hide), findsOneWidget);
      }
      await tester.pumpAndSettle();
      expect(find.text(strings.archive.hide).evaluate().length, lessThan(2));
    });

    testWidgets('no menu while selecting', (tester) async {
      final rig = await pumpList(tester, onMarkRead: (_) {});
      rig.controller.toggle(chatId(1));
      await tester.pump();
      await tester.longPress(archiveTitle());
      await tester.pumpAndSettle();
      expect(find.text(strings.archive.hide), findsNothing);
    });
  });

  group('hidden, with a pull', () {
    testWidgets('the list starts under the row; to the top stops there', (
      tester,
    ) async {
      final rig = await pumpList(tester, hidden: true);
      final extent = extentOf(tester);
      expect(offsetOf(tester), closeTo(extent, 0.5));
      expect(tester.getTopLeft(find.text('Chat 1')).dy, greaterThan(0));
      expect(tester.getBottomLeft(archiveTitle()).dy, lessThan(0));

      rig.controller.jumpTo(600);
      await tester.pump();
      rig.controller.scrollToTop();
      await tester.pumpAndSettle();
      expect(offsetOf(tester), closeTo(extent, 0.5));
    });

    testWidgets('a fling up stops under the row', (tester) async {
      final rig = await pumpList(tester, hidden: true);
      rig.controller.jumpTo(500);
      await tester.pump();
      await tester.fling(find.byType(ChatListView), const Offset(0, 400), 3000);
      await tester.pumpAndSettle();
      expect(offsetOf(tester), closeTo(extentOf(tester), 0.5));
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
    });

    testWidgets('a pull held past the line reveals the row', (tester) async {
      final rig = await pumpList(tester, hidden: true);
      final heard = <ChatListArchiveRow>[];
      rig.controller.addArchiveListener(heard.add);
      await pull(tester, hold: const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(heard, [ChatListArchiveRow.shown]);
      expect(offsetOf(tester), closeTo(0, 0.5));
      expect(tester.getTopLeft(archiveTitle()).dy, greaterThan(0));
      expect(find.byType(ChatListArchivePullCover), findsNothing);
    });

    testWidgets('a short pull sends the row back', (tester) async {
      final rig = await pumpList(tester, hidden: true);
      await pull(tester, steps: 6);
      await tester.pumpAndSettle();
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      expect(offsetOf(tester), closeTo(extentOf(tester), 0.5));
    });

    testWidgets('the cover reads pull, then release once armed', (
      tester,
    ) async {
      await pumpList(tester, hidden: true);
      final finger = await tester.startGesture(const Offset(200, 300));
      for (var i = 0; i < 6; i++) {
        await finger.moveBy(const Offset(0, 15));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(ChatListArchivePullCover), findsOneWidget);
      expect(find.text(strings.archive.pullDown), findsOneWidget);
      expectChromeText(tester, within: find.byType(ChatListArchivePullCover));
      for (var i = 0; i < 14; i++) {
        await finger.moveBy(const Offset(0, 15));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 300));
      await finger.moveBy(const Offset(0, 1));
      await tester.pumpAndSettle();
      expect(find.text(strings.archive.release), findsOneWidget);
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('shown and scrolled fully away: hidden again', (tester) async {
      final rig = await pumpList(tester, hidden: true);
      await pull(tester, hold: const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(rig.controller.archiveRow, ChatListArchiveRow.shown);
      rig.controller.jumpTo(300);
      await tester.pump();
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
    });

    testWidgets('the avatar is blue while hidden, grey while pinned', (
      tester,
    ) async {
      await pumpList(tester, hidden: true);
      expect(
        tester
            .widget<ChatListArchiveAvatar>(
              find.byType(ChatListArchiveAvatar, skipOffstage: false),
            )
            .hidden,
        isTrue,
      );
    });
  });

  // The pull's states, each with its trigger, under a host's header: the
  // rows start [top] down, under a strip the list's top padding ends at.
  group('the pull, state by state', () {
    const top = 120.0;
    const padding = EdgeInsets.only(top: top);

    Finder band() => find.byType(ChatListArchivePullCover);

    // The archive row's painted part, in global coordinates.
    Rect paintedRow(WidgetTester tester) {
      final cell = find.byType(ChatListArchiveCell, skipOffstage: false);
      final clip = tester.renderObject<RenderClipRect>(
        find
            .ancestor(
              of: cell,
              matching: find.byWidgetPredicate(
                (widget) => switch (widget) {
                  ClipRect(clipper: _?) => true,
                  _ => false,
                },
              ),
            )
            .first,
      );
      final rect = clip.clipper!.getClip(clip.size);
      return rect.shift(clip.localToGlobal(Offset.zero));
    }

    // A finger pulling from the list's middle by [steps] of [by], then held
    // past the line when [hold]; not lifted.
    Future<TestGesture> pullHeld(
      WidgetTester tester, {
      int steps = 20,
      double by = 15,
      bool hold = true,
    }) async {
      final finger = await tester.startGesture(const Offset(200, 400));
      for (var i = 0; i < steps; i++) {
        await finger.moveBy(Offset(0, by));
        await tester.pump(const Duration(milliseconds: 16));
      }
      if (hold) {
        await tester.pump(const Duration(milliseconds: 300));
        await finger.moveBy(const Offset(0, 1));
        await tester.pump();
      }
      return finger;
    }

    testWidgets('rest, hidden: no row pixels under the strip', (tester) async {
      final scrolled = <double>[];
      await pumpList(
        tester,
        hidden: true,
        padding: padding,
        onScrolled: scrolled.add,
      );
      final painted = paintedRow(tester);
      expect(painted.height, 0);
      expect(painted.top, greaterThanOrEqualTo(top - 0.5));
      expect(band(), findsNothing);
      expect(scrolled.last, 0);
    });

    testWidgets('pulling under the line: an opaque band at the top padding, '
        'the header still', (tester) async {
      final scrolled = <double>[];
      final rig = await pumpList(
        tester,
        hidden: true,
        padding: padding,
        onScrolled: scrolled.add,
      );
      final finger = await pullHeld(tester, steps: 6, hold: false);
      expect(band(), findsOneWidget);
      final rect = tester.getRect(band());
      expect(rect.top, closeTo(top, 0.5));
      expect(rect.height, closeTo(extentOf(tester) - offsetOf(tester), 0.5));
      // The row is painted only under the band.
      final painted = paintedRow(tester);
      expect(painted.top, greaterThanOrEqualTo(top - 0.5));
      expect(painted.bottom, lessThanOrEqualTo(rect.bottom + 0.5));
      expect(find.text(strings.archive.pullDown), findsOneWidget);
      expectChromeText(tester, within: band());
      expect(scrolled.every((value) => value == 0), isTrue);
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('armed: the words read release', (tester) async {
      await pumpList(tester, hidden: true, padding: padding);
      final finger = await pullHeld(tester);
      await tester.pumpAndSettle();
      expect(find.text(strings.archive.release), findsOneWidget);
      expect(tester.widget<ChatListArchivePullCover>(band()).armed, isTrue);
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('released armed: revealed, and the reveal stays after the '
        'settle', (tester) async {
      final scrolled = <double>[];
      final rig = await pumpList(
        tester,
        hidden: true,
        padding: padding,
        onScrolled: scrolled.add,
      );
      final finger = await pullHeld(tester);
      await finger.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      expect(rig.controller.archiveRow, ChatListArchiveRow.shown);
      expect(offsetOf(tester), 0);
      expect(band(), findsNothing);
      expect(paintedRow(tester).height, closeTo(extentOf(tester), 0.5));
      // The header never moved: neither the reveal nor the settle.
      expect(scrolled.every((value) => value == 0), isTrue);
    });

    testWidgets('released armed in a short list, the finger lifting upward: '
        "the settle ends at the row's top", (tester) async {
      final scrolled = <double>[];
      final rig = await pumpList(
        tester,
        cached: [
          for (var n = 1; n <= 4; n++) chat(n, ago: n),
          chat(30, title: 'Old news', folder: ChatFolder.archive),
        ],
        hidden: true,
        padding: padding,
        onScrolled: scrolled.add,
      );
      final finger = await pullHeld(tester);
      // The lift drifts up, and the reveal drops the room kept under the
      // short list while the settle runs.
      for (var i = 0; i < 3; i++) {
        await finger.moveBy(const Offset(0, -6));
        await tester.pump(const Duration(milliseconds: 8));
      }
      await finger.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      expect(rig.controller.archiveRow, ChatListArchiveRow.shown);
      expect(offsetOf(tester), 0);
      expect(scrolled.every((value) => value == 0), isTrue);
    });

    testWidgets('released under the line: hidden again, cleanly', (
      tester,
    ) async {
      final rig = await pumpList(tester, hidden: true, padding: padding);
      final finger = await pullHeld(tester, steps: 6, hold: false);
      await finger.up();
      await tester.pumpAndSettle();
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      expect(offsetOf(tester), closeTo(extentOf(tester), 0.5));
      expect(band(), findsNothing);
      expect(paintedRow(tester).height, 0);
    });

    testWidgets('shown, scrolled away: hidden, the header moving on '
        'without a jump', (tester) async {
      final scrolled = <double>[];
      final rig = await pumpList(
        tester,
        hidden: true,
        padding: padding,
        onScrolled: scrolled.add,
      );
      final finger = await pullHeld(tester);
      await finger.up();
      await tester.pumpAndSettle();
      final extent = extentOf(tester);
      scrolled.clear();
      final up = await tester.startGesture(const Offset(200, 500));
      for (var i = 0; i < 20; i++) {
        await up.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await up.up();
      await tester.pumpAndSettle();
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      // Rows past the row's top count from it: no jump at the conceal.
      for (var i = 1; i < scrolled.length; i++) {
        expect(scrolled[i] - scrolled[i - 1], lessThanOrEqualTo(20));
      }
      expect(scrolled.last, closeTo(offsetOf(tester) - extent, 0.5));
    });

    testWidgets('pinned, hidden by its swipe: the list scrolls it away', (
      tester,
    ) async {
      final rig = await pumpList(tester, padding: padding);
      expect(offsetOf(tester), 0);
      rig.controller.hideArchive();
      await tester.pumpAndSettle();
      expect(offsetOf(tester), closeTo(extentOf(tester), 0.5));
      expect(paintedRow(tester).height, 0);
    });

    testWidgets('shown, pinned by its swipe: it stays, drawn whole', (
      tester,
    ) async {
      final rig = await pumpList(tester, hidden: true, padding: padding);
      final finger = await pullHeld(tester);
      await finger.up();
      await tester.pumpAndSettle();
      rig.controller.pinArchive();
      await tester.pumpAndSettle();
      expect(rig.controller.archiveRow, ChatListArchiveRow.pinned);
      expect(offsetOf(tester), 0);
      expect(
        find.ancestor(
          of: find.byType(ChatListArchiveCell),
          matching: find.byWidgetPredicate(
            (widget) => switch (widget) {
              ClipRect(clipper: _?) => true,
              _ => false,
            },
          ),
        ),
        findsNothing,
      );
    });

    testWidgets("diagnostics: armed, released, the row's state, settled", (
      tester,
    ) async {
      final diagnostics = RecordingDiagnostics.install();
      await pumpList(tester, hidden: true, padding: padding);
      final finger = await pullHeld(tester);
      await finger.up();
      await tester.pumpAndSettle();
      final events = diagnostics.whereCategory(ChatEventCategory.chatList);
      expect(events.map((event) => event.op), [
        ChatListArchivePullOp.pullArmed,
        ChatListArchivePullOp.pullReleased,
        ChatListArchivePullOp.rowState,
        ChatListArchivePullOp.pullSettled,
      ]);
      expect(events[1].fields['outcome'], 'reveal');
      expect(events[2].fields['from'], 'hidden');
      expect(events[2].fields['to'], 'shown');
      expect(events[3].fields['offset'], 0);
    });
  });

  // A quick pull: a flick down and away, the finger never resting.
  group('quick pulls', () {
    // A flick from the list's middle: [steps] moves of [by] a frame apart,
    // lifted at once.
    Future<void> flick(
      WidgetTester tester, {
      int steps = 8,
      double by = 40,
    }) async {
      final finger = await tester.startGesture(const Offset(200, 300));
      for (var i = 0; i < steps; i++) {
        await finger.moveBy(Offset(0, by));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
    }

    testWidgets('one flick past the line, under 200 ms: the row goes back', (
      tester,
    ) async {
      final diagnostics = RecordingDiagnostics.install();
      final rig = await pumpList(tester, hidden: true);
      await flick(tester);
      await tester.pumpAndSettle();
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      expect(offsetOf(tester), closeTo(extentOf(tester), 0.5));
      final released = diagnostics
          .whereCategory(ChatEventCategory.chatList)
          .where((event) => event.op == ChatListArchivePullOp.pullReleased)
          .single;
      expect(released.fields['outcome'], 'conceal');
      expect(
        released.fields['shown']! as double,
        greaterThan(extentOf(tester) * 0.85),
      );
      expect(released.fields['heldMs']! as int, lessThan(200));
    });

    testWidgets('flicks one after another, each catching the row on its way '
        'back: the time adds up and the row is revealed', (tester) async {
      final rig = await pumpList(tester, hidden: true);
      final heard = <ChatListArchiveRow>[];
      rig.controller.addArchiveListener(heard.add);
      await flick(tester);
      // The row on its way back, still in view.
      await tester.pump(const Duration(milliseconds: 40));
      expect(offsetOf(tester), lessThan(extentOf(tester) - 4));
      await flick(tester, steps: 6);
      await tester.pumpAndSettle();
      expect(heard, [ChatListArchiveRow.shown]);
      expect(offsetOf(tester), closeTo(0, 0.5));
    });

    testWidgets('a flick after the row has gone: its own clock, the row goes '
        'back', (tester) async {
      final rig = await pumpList(tester, hidden: true);
      await flick(tester);
      await tester.pumpAndSettle();
      await flick(tester);
      await tester.pumpAndSettle();
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
    });

    // A pull past the line, then the same finger flung back up: [moves]
    // of [by] a frame apart, lifted moving.
    Future<void> pullThenFlingUp(
      WidgetTester tester, {
      required int moves,
      double by = 45,
      bool hold = true,
      Duration step = const Duration(milliseconds: 16),
      List<double>? offsets,
    }) async {
      // The moves carry their times, so the lift has the finger's speed.
      var at = Duration.zero;
      const frame = Duration(milliseconds: 16);
      final finger = await tester.startGesture(const Offset(200, 300));
      // Held: a slow pull armed past the line; quick: a flick deep into
      // the band, under the pull's wait.
      final down = hold ? frame : const Duration(milliseconds: 10);
      for (var i = 0; i < (hold ? 20 : 12); i++) {
        at += down;
        await finger.moveBy(Offset(0, hold ? 15 : 60), timeStamp: at);
        await tester.pump(down);
      }
      if (hold) {
        at += const Duration(milliseconds: 300);
        await tester.pump(const Duration(milliseconds: 300));
        await finger.moveBy(const Offset(0, 1), timeStamp: at);
        await tester.pump();
      } else {
        // A beat at the turn: the lift's speed is the way back's alone.
        const turn = Duration(milliseconds: 45);
        at += turn;
        await tester.pump(turn);
      }
      for (var i = 0; i < moves; i++) {
        at += step;
        await finger.moveBy(Offset(0, -by), timeStamp: at);
        await tester.pump(step);
      }
      await finger.up(timeStamp: at);
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        offsets?.add(offsetOf(tester));
      }
      await tester.pumpAndSettle();
    }

    // Every frame moved on toward the end (no stall, no way back) and no
    // frame jumped past the fling's own pace.
    void expectFlungOn(List<double> offsets) {
      for (var i = 1; i < offsets.length; i++) {
        expect(offsets[i], greaterThanOrEqualTo(offsets[i - 1] - 0.01));
        expect(offsets[i] - offsets[i - 1], lessThan(200));
      }
    }

    testWidgets('a pull turned back under the line and flung up, the row '
        'still out: the list flings on, never back to the row', (tester) async {
      final rig = await pumpList(
        tester,
        hidden: true,
        padding: const EdgeInsets.only(top: 120),
        collapseExtent: 48,
      );
      final top = extentOf(tester);
      final offsets = <double>[];
      await pullThenFlingUp(tester, moves: 2, by: 30, offsets: offsets);
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      expect(find.byType(ChatListArchivePullCover), findsNothing);
      // The fling carried the list well past the row and its header.
      expect(offsetOf(tester), greaterThan(top + 48 + 100));
      expectFlungOn(offsets);
    });

    testWidgets('a quick pull into the band, flung back up at once: the '
        'band goes as the list flings on', (tester) async {
      final rig = await pumpList(
        tester,
        hidden: true,
        padding: const EdgeInsets.only(top: 120),
        collapseExtent: 48,
      );
      final top = extentOf(tester);
      final offsets = <double>[];
      await pullThenFlingUp(
        tester,
        moves: 4,
        by: 7,
        hold: false,
        step: const Duration(milliseconds: 2),
        offsets: offsets,
      );
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      expect(find.byType(ChatListArchivePullCover), findsNothing);
      expect(offsetOf(tester), greaterThan(top));
      expectFlungOn(offsets);
    });

    testWidgets('a pull turned back past the row and flung up: the list '
        'flings on, the header stays collapsed', (tester) async {
      final scrolled = <double>[];
      final rig = await pumpList(
        tester,
        hidden: true,
        padding: const EdgeInsets.only(top: 120),
        onScrolled: scrolled.add,
        collapseExtent: 48,
      );
      final top = extentOf(tester);
      final offsets = <double>[];
      await pullThenFlingUp(tester, moves: 8, offsets: offsets);
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      expect(offsetOf(tester), greaterThan(top + 48 + 100));
      for (var i = 1; i < offsets.length; i++) {
        expect(offsets[i], greaterThanOrEqualTo(offsets[i - 1] - 0.01));
      }
      expect(scrolled.last, greaterThan(48));
    });

    testWidgets('a pull turned back slowly and lifted at rest: under the '
        'row, as before', (tester) async {
      final rig = await pumpList(tester, hidden: true);
      final finger = await tester.startGesture(const Offset(200, 300));
      for (var i = 0; i < 20; i++) {
        await finger.moveBy(const Offset(0, 15));
        await tester.pump(const Duration(milliseconds: 16));
      }
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(0, -5));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump(const Duration(milliseconds: 200));
      await finger.up();
      await tester.pumpAndSettle();
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      expect(offsetOf(tester), closeTo(extentOf(tester), 0.5));
    });

    testWidgets('a fling toward the top never pulls the row', (tester) async {
      final rig = await pumpList(tester, hidden: true);
      rig.controller.jumpTo(400);
      await tester.pump();
      await tester.fling(find.byType(ChatListView), const Offset(0, 600), 6000);
      await tester.pumpAndSettle();
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      expect(find.byType(ChatListArchivePullCover), findsNothing);
      expect(offsetOf(tester), closeTo(extentOf(tester), 0.5));
    });
  });

  // The host's header collapsing with the rows: state × trigger → where
  // the list stands and what the header hears.
  group('the header collapse', () {
    const collapse = 48.0;
    const padding = EdgeInsets.only(top: 120);

    // A drag of [dy] past the touch slop in [steps] slow moves, lifted at
    // rest.
    Future<void> drag(WidgetTester tester, double dy, {int steps = 10}) async {
      final finger = await tester.startGesture(const Offset(200, 400));
      await finger.moveBy(Offset(0, dy.sign * kTouchSlop));
      await tester.pump(const Duration(milliseconds: 50));
      for (var i = 0; i < steps; i++) {
        await finger.moveBy(Offset(0, dy / steps));
        await tester.pump(const Duration(milliseconds: 50));
      }
      // At rest before the lift: no fling.
      await tester.pump(const Duration(milliseconds: 200));
      await finger.up();
      await tester.pumpAndSettle();
    }

    double maxOf(WidgetTester tester) => tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position
        .maxScrollExtent;

    List<ChatSummary> few(int count, {bool archive = true}) => [
      for (var n = 1; n <= count; n++) chat(n, ago: n),
      if (archive) chat(30, title: 'Old news', folder: ChatFolder.archive),
    ];

    testWidgets('a slow drag up and down: the header follows pixel for '
        'pixel', (tester) async {
      final scrolled = <double>[];
      await pumpList(
        tester,
        padding: padding,
        onScrolled: scrolled.add,
        collapseExtent: collapse,
      );
      await drag(tester, -30);
      final up = offsetOf(tester);
      expect(up, inInclusiveRange(20, 30));
      expect(scrolled.last, closeTo(up, 0.5));
      await drag(tester, 15);
      expect(offsetOf(tester), lessThan(up));
      expect(scrolled.last, closeTo(offsetOf(tester), 0.5));
    });

    testWidgets('released half collapsed: it stays, no snap', (tester) async {
      final scrolled = <double>[];
      await pumpList(
        tester,
        padding: padding,
        onScrolled: scrolled.add,
        collapseExtent: collapse,
      );
      await drag(tester, -24);
      final half = scrolled.last;
      expect(half, inExclusiveRange(0, collapse));
      await tester.pump(const Duration(seconds: 1));
      expect(scrolled.last, half);
      expect(offsetOf(tester), closeTo(half, 0.5));
    });

    testWidgets('a fling down: the header collapses with the rows', (
      tester,
    ) async {
      final scrolled = <double>[];
      await pumpList(
        tester,
        padding: padding,
        onScrolled: scrolled.add,
        collapseExtent: collapse,
      );
      await tester.fling(
        find.byType(ChatListView),
        const Offset(0, -300),
        3000,
      );
      await tester.pumpAndSettle();
      expect(scrolled.last, greaterThan(collapse));
    });

    testWidgets('hidden row, a fling toward the top: it stops with the '
        'header collapsed', (tester) async {
      final scrolled = <double>[];
      final rig = await pumpList(
        tester,
        hidden: true,
        padding: padding,
        onScrolled: scrolled.add,
        collapseExtent: collapse,
      );
      rig.controller.jumpTo(600);
      await tester.pump();
      await tester.fling(find.byType(ChatListView), const Offset(0, 500), 5000);
      await tester.pumpAndSettle();
      expect(offsetOf(tester), closeTo(extentOf(tester) + collapse, 0.5));
      expect(scrolled.last, closeTo(collapse, 0.5));
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      // A drag then opens the header.
      await drag(tester, 30);
      expect(scrolled.last, lessThan(collapse - 10));
      expect(scrolled.last, closeTo(offsetOf(tester) - extentOf(tester), 0.5));
    });

    testWidgets('hidden row, a fling from inside the collapse: under the '
        'row, the header open', (tester) async {
      final scrolled = <double>[];
      final rig = await pumpList(
        tester,
        hidden: true,
        padding: padding,
        onScrolled: scrolled.add,
        collapseExtent: collapse,
      );
      rig.controller.jumpTo(extentOf(tester) + 20);
      await tester.pump();
      await tester.fling(find.byType(ChatListView), const Offset(0, 60), 2000);
      await tester.pumpAndSettle();
      expect(rig.controller.archiveRow, ChatListArchiveRow.hidden);
      expect(offsetOf(tester), closeTo(extentOf(tester), 0.5));
      expect(scrolled.last, 0);
    });

    testWidgets('hidden row, a scroll to the top: the header opens', (
      tester,
    ) async {
      final scrolled = <double>[];
      final rig = await pumpList(
        tester,
        hidden: true,
        padding: padding,
        onScrolled: scrolled.add,
        collapseExtent: collapse,
      );
      rig.controller.jumpTo(800);
      await tester.pump();
      rig.controller.scrollToTop();
      await tester.pumpAndSettle();
      expect(offsetOf(tester), closeTo(extentOf(tester), 0.5));
      expect(scrolled.last, 0);
    });

    testWidgets('pinned row, a fling toward the top: to the top, the header '
        'open', (tester) async {
      final scrolled = <double>[];
      final rig = await pumpList(
        tester,
        padding: padding,
        onScrolled: scrolled.add,
        collapseExtent: collapse,
      );
      rig.controller.jumpTo(600);
      await tester.pump();
      await tester.fling(find.byType(ChatListView), const Offset(0, 500), 5000);
      await tester.pumpAndSettle();
      expect(offsetOf(tester), 0);
      expect(scrolled.last, 0);
    });

    for (final (name, archive, hidden) in [
      ('no archive', false, false),
      ('a pinned row', true, false),
      ('a hidden row', true, true),
    ]) {
      testWidgets('a short list with $name: the header collapses whole', (
        tester,
      ) async {
        final scrolled = <double>[];
        await pumpList(
          tester,
          cached: few(3, archive: archive),
          hidden: hidden,
          padding: padding,
          onScrolled: scrolled.add,
          collapseExtent: collapse,
        );
        final row = archive ? extentOf(tester) : 0.0;
        expect(maxOf(tester), closeTo(row + collapse, 0.5));
        await drag(tester, -300);
        expect(scrolled.last, greaterThanOrEqualTo(collapse - 0.5));
      });
    }

    testWidgets('rows archived one by one from the bottom of a scrolled '
        'list: the header always agrees with the rows', (tester) async {
      final diagnostics = RecordingDiagnostics.install();
      final scrolled = <double>[];
      final rig = await pumpList(
        tester,
        cached: const [],
        server: [
          for (var n = 1; n <= 16; n++) chat(n, ago: n),
          chat(30, title: 'Old news', folder: ChatFolder.archive),
        ],
        padding: padding,
        onScrolled: scrolled.add,
        collapseExtent: collapse,
      );
      rig.engine.launched();
      await tester.pumpAndSettle();
      rig.controller.jumpTo(maxOf(tester));
      await tester.pump();
      for (var n = 16; n >= 3; n--) {
        rig.source.append([
          SyncUpdate.chatSummary(chat(n, ago: n, folder: ChatFolder.archive)),
        ]);
        await tester.pumpAndSettle();
        // The pinned row is one of the rows: the header hears the offset.
        expect(scrolled.last, closeTo(offsetOf(tester), 0.5), reason: '$n');
        expect(offsetOf(tester), lessThanOrEqualTo(maxOf(tester) + 0.5));
      }
      // Short now: the list still scrolls the row and the collapse away.
      expect(maxOf(tester), closeTo(extentOf(tester) + collapse, 0.5));
      expect(
        diagnostics
            .whereCategory(ChatEventCategory.chatList)
            .where(
              (event) => event.op == ChatListArchivePullOp.offsetCorrected,
            ),
        isNotEmpty,
      );
    });
  });

  testWidgets('hidden with no pull: the row leaves the list', (tester) async {
    final rig = await pumpList(tester, pull: ArchivePullPolicy.none);
    expect(archiveTitle(), findsOneWidget);
    rig.controller.hideArchive();
    await tester.pumpAndSettle();
    expect(archiveTitle(), findsNothing);
    expect(tester.getTopLeft(rowOf(1)).dy, closeTo(0, 0.5));
    rig.controller.pinArchive();
    await tester.pumpAndSettle();
    expect(archiveTitle(), findsOneWidget);
  });

  testWidgets('the first archived chat while hidden keeps the row out of '
      'view', (tester) async {
    final rig = await pumpList(
      tester,
      cached: const [],
      server: [for (var n = 1; n <= 20; n++) chat(n, ago: n)],
      hidden: true,
    );
    rig.engine.launched();
    await tester.pumpAndSettle();
    expect(archiveTitle(), findsNothing);
    expect(offsetOf(tester), 0);
    rig.source.append([
      SyncUpdate.chatSummary(
        chat(40, title: 'New', folder: ChatFolder.archive),
      ),
    ]);
    await tester.pump();
    await tester.pump();
    expect(offsetOf(tester), closeTo(extentOf(tester), 0.5));
    expect(tester.getTopLeft(rowOf(1)).dy, closeTo(0, 0.5));
  });
}

// The chrome's scopes above the navigator, as an app mounts them, so a
// menu in the root overlay finds them; 400 × 700.
Widget _overlayHost(Widget child) => MaterialApp(
  builder: (context, navigator) => ChromeThemeScope(
    palette: const ChromePalette.light(),
    child: ChromeStringsScope(
      strings: ChromeStringsPresets.english,
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(size: const Size(400, 700), alwaysUse24HourFormat: true),
        child: navigator!,
      ),
    ),
  ),
  home: ChromeTextRoot(
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 400, height: 700, child: child),
    ),
  ),
);
