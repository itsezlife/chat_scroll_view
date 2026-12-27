import 'dart:math' as math;
import 'dart:ui' show ImageByteFormat, lerpDouble;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view/testing.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swipe_pager/swipe_pager.dart';

import 'chat_list_support.dart';

// The test font draws each glyph a square of its size: the tabs fit in
// this width with "All chats" whole.
const double _width = 600;

const _look = ChatListFilterTabsStyle.android;

const _groups = ChatFilterId(2);
const _unread = ChatFilterId(3);

ChatFilters _filters() => ChatFilters([
  ChatFilter(id: _groups, title: 'Groups', kinds: ChatFilterKinds.groups),
  ChatFilter(
    id: _unread,
    title: 'Unread',
    kinds: ChatFilterKinds.all,
    excludeRead: true,
  ),
]);

final class _Rig {
  _Rig(this.commands, this.pages, this.pager, this.editing);

  final FakeChatListCommands commands;
  final ChatListPages pages;
  final SwipePagerController pager;
  final ChatListFilterTabsEditing editing;
  final List<ChatFilterId?> edits = [];
  final List<ChatFilterId> deletes = [];
  final List<ChatListScope> reads = [];
}

/// The folder tabs over the paged chat list: the strip and its counters,
/// the indicator on the pager's position, a tap (and a burst of taps), the
/// tab menu (and a burst of long presses), the edit mode, who takes the
/// horizontal drag, the keys, an empty folder.
void main() {
  List<ChatSummary> chats() => [
    chat(1, kind: ChatKind.group, unread: 2),
    chat(2, ago: 2, unread: 1),
    chat(3, ago: 3, kind: ChatKind.group),
    chat(4, ago: 4),
  ];

  Future<_Rig> pump(
    WidgetTester tester, {
    ChatFilters? filters,
    ChatSwipeAction? action = ChatSwipeAction.changeFolder,
    bool shortcuts = false,
    ChatListFilterTabsStyle? style,
  }) async {
    final commands = FakeChatListCommands(
      chats(),
      filters: filters ?? _filters(),
    );
    final pages = ChatListPages(
      create: (scope) => ChatListController(scope: scope, swipeAction: action),
      filters: commands.data.filters,
    );
    final pager = SwipePagerController();
    final editing = ChatListFilterTabsEditing();
    final rig = _Rig(commands, pages, pager, editing);
    addTearDown(() {
      editing.dispose();
      pages.dispose();
      pager.dispose();
      commands.data.dispose();
    });
    commands.data.addFiltersListener(pages.showFilters);
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            ChatListFilterTabs(
              pages: pages,
              pager: pager,
              dataSource: commands.data,
              editing: editing,
              style: style,
              actions: ChatListFilterTabActions(
                onEdit: rig.edits.add,
                onDelete: rig.deletes.add,
                onMarkRead: rig.reads.add,
                onMuteAll: (chats, {required mute}) {},
              ),
            ),
            Expanded(
              child: ChatListFilterPager(
                pages: pages,
                controller: pager,
                editing: editing,
                shortcuts: shortcuts,
                swipePolicy: ChatListSwipePolicy.$Android,
                pageBuilder: (context, scope, controller) => ChatListView(
                  dataSource: commands.data,
                  controller: controller,
                  now: () => chatListNow,
                  swipePolicy: ChatListSwipePolicy.$Android,
                  emptyBuilder: (_) => const ChatListFilterEmpty(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await commands.data.load();
    await tester.pump();
    return rig;
  }

  Finder tab(ChatListScope scope) =>
      find.byKey(ChatListFilterTabs.tabKey(scope));

  Finder row(int n) => find.byKey(ValueKey<Object>(chatId(n)));

  int counterOf(WidgetTester tester, ChatListScope scope) {
    final badges = find.descendant(
      of: tab(scope),
      matching: find.byType(ChromeCounterBadge),
    );
    if (badges.evaluate().isEmpty) return 0;
    return tester.widget<ChromeCounterBadge>(badges).count;
  }

  group('the strip', () {
    testWidgets(
      'at a large text size each title is drawn in the width kept for '
      'it, grown as far as the pill lets it',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pump(tester);

        expect(tester.takeException(), isNull);
        for (final title in ['Groups', 'Unread']) {
          final text = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.byType(ChatListFilterTabs),
              matching: find.text(title),
            ),
          );
          expect(text.size.width, closeTo(title.length * 14 * 1.3, 1));
          expect(text.didExceedMaxLines, isFalse);
          expect(text.size.height, lessThan(_look.indicatorHeight));
        }
      },
    );

    testWidgets('"All chats" and each folder, in the chrome text', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('All chats'), findsOneWidget);
      expect(find.text('Groups'), findsOneWidget);
      expect(find.text('Unread'), findsOneWidget);
      expect(
        tester.getSize(find.byType(ChatListFilterTabs)).height,
        _look.height,
      );
      expectChromeText(tester, within: find.byType(ChatListFilterTabs));
    });

    testWidgets('no folder: no strip, it takes no room', (tester) async {
      await pump(tester, filters: ChatFilters.empty);
      expect(find.text('All chats'), findsNothing);
      expect(tester.getSize(find.byType(ChatListFilterTabs)).height, 0);
    });

    testWidgets('the last folder gone: the strip hides; the first one '
        'shows it', (tester) async {
      final rig = await pump(tester);
      rig.commands.deleteFilter(_groups);
      rig.commands.deleteFilter(_unread);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(ChatListFilterTabs)).height, 0);
      rig.commands.saveFilter(
        ChatFilter(id: _groups, title: 'Groups', kinds: ChatFilterKinds.groups),
      );
      await tester.pumpAndSettle();
      expect(find.text('Groups'), findsOneWidget);
    });

    testWidgets('each tab counts its unread chats', (tester) async {
      final rig = await pump(tester);
      expect(counterOf(tester, ChatListScope.main), 2);
      expect(counterOf(tester, const ChatListScope.filter(_groups)), 1);
      expect(counterOf(tester, const ChatListScope.filter(_unread)), 2);
      rig.commands.markRead({chatId(1)});
      await tester.pump();
      expect(counterOf(tester, ChatListScope.main), 1);
      expect(counterOf(tester, const ChatListScope.filter(_groups)), 0);
    });

    testWidgets('the tabs fit: the spare width is split among them', (
      tester,
    ) async {
      await pump(tester);
      final widths = [
        for (final scope in [
          ChatListScope.main,
          const ChatListScope.filter(_groups),
          const ChatListScope.filter(_unread),
        ])
          tester.getSize(tab(scope)).width,
      ];
      final total = widths.reduce((a, b) => a + b);
      // The width less the strip's margins and the list's padding.
      expect(
        total,
        moreOrLessEquals(
          _width - _look.insets.horizontal - _look.listPadding * 2,
          epsilon: 0.5,
        ),
      );
      // The first tab starts 15.5 in from the screen's side.
      expect(
        tester.getTopLeft(tab(ChatListScope.main)).dx,
        moreOrLessEquals(_look.insets.left + _look.listPadding, epsilon: 0.5),
      );
    });

    testWidgets('the glass pill stands 10.666 clear of every side', (
      tester,
    ) async {
      await pump(tester);
      final pill = tester.getRect(
        find.descendant(
          of: find.byType(ChatListFilterTabs),
          matching: find.byType(GlassSurface),
        ),
      );
      final strip = tester.getRect(find.byType(ChatListFilterTabs));
      final inset = _look.insets.left;
      expect(pill.left - strip.left, moreOrLessEquals(inset, epsilon: 0.01));
      expect(strip.right - pill.right, moreOrLessEquals(inset, epsilon: 0.01));
      expect(
        pill.height,
        moreOrLessEquals(_look.height - _look.insets.vertical, epsilon: 0.01),
      );
    });
  });

  group('the indicator', () {
    RenderObject painted(WidgetTester tester) => tester.renderObject(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            '${widget.painter.runtimeType}' == '_IndicatorPainter',
      ),
    );
    // The pill's bounds on the screen.
    Rect pill(WidgetTester tester) {
      late Rect bounds;
      expect(
        painted(tester),
        paints..something((method, arguments) {
          if (method != #drawRRect) return false;
          bounds = (arguments[0] as RRect).outerRect;
          return true;
        }),
      );
      final box = painted(tester) as RenderBox;
      return box.localToGlobal(bounds.topLeft) & bounds.size;
    }

    Color titleColor(WidgetTester tester, String title) =>
        tester.widget<Text>(find.text(title)).style!.color!;

    testWidgets('fills the shown tab, the spare width it got included, '
        'and stands as far from the glass at its end as over it', (
      tester,
    ) async {
      await pump(tester);
      final slot = tester.getRect(tab(ChatListScope.main));
      final glass = tester.getRect(
        find.descendant(
          of: find.byType(ChatListFilterTabs),
          matching: find.byType(GlassSurface),
        ),
      );
      final at = pill(tester);
      expect(at.left, moreOrLessEquals(slot.left - 0.5, epsilon: 0.01));
      expect(at.right, moreOrLessEquals(slot.right + 0.5, epsilon: 0.01));
      expect(at.height, 28);
      expect(
        at.left - glass.left,
        moreOrLessEquals(at.top - glass.top, epsilon: 0.05),
      );
    });

    testWidgets('a swipe moves and stretches it evenly between two tabs', (
      tester,
    ) async {
      await pump(tester);
      final from = pill(tester);
      final gesture = await tester.startGesture(tester.getCenter(row(3)));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(const Offset(-_width / 2, 0));
      await tester.pump();
      final to = tester.getRect(tab(const ChatListScope.filter(_groups)));
      final position = tester
          .widget<ChatListFilterTabs>(find.byType(ChatListFilterTabs))
          .pager
          .position;
      expect(position, inExclusiveRange(0.3, 0.7));
      expect(
        pill(tester).left,
        moreOrLessEquals(
          lerpDouble(from.left, to.left - 0.5, position)!,
          epsilon: 0.01,
        ),
      );
      expect(
        pill(tester).width,
        moreOrLessEquals(
          lerpDouble(from.width, to.width + 1, position)!,
          epsilon: 0.01,
        ),
      );
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a tap past a tab goes straight there: the tab between '
        'never lights', (tester) async {
      await pump(tester);
      final idle = titleColor(tester, 'Groups');
      final from = pill(tester);
      await tester.tap(tab(const ChatListScope.filter(_unread)));
      await tester.pump();
      final to = tester.getRect(tab(const ChatListScope.filter(_unread)));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(titleColor(tester, 'Groups'), idle);
        final at = pill(tester);
        // Its left and its width are as far along as each other.
        expect(
          (at.left - from.left) / (to.left - 0.5 - from.left),
          moreOrLessEquals(
            (at.width - from.width) / (to.width + 1 - from.width),
            epsilon: 0.01,
          ),
        );
      }
      await tester.pumpAndSettle();
      expect(titleColor(tester, 'Groups'), idle);
      expect(titleColor(tester, 'Unread'), isNot(idle));
    });
  });

  group('a tab\'s press', () {
    Finder ink() => find.descendant(
      of: tab(ChatListScope.main),
      matching: find.byType(ChromeInk),
    );

    // Whether the main tab's ink draws a colour that can be seen.
    bool drawn(WidgetTester tester) {
      if (ink().evaluate().isEmpty) return false;
      final paint = find.descendant(
        of: ink(),
        matching: find.byType(CustomPaint),
      );
      final visible = paints
        ..something(
          (_, arguments) =>
              arguments.whereType<Paint>().any((paint) => paint.color.a > 0),
        );
      return (visible as Matcher).matches(
        tester.renderObject(paint.first),
        <Object?, Object?>{},
      );
    }

    Future<bool> drawnHeld(WidgetTester tester) async {
      final touch = await tester.startGesture(
        tester.getCenter(tab(ChatListScope.main)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      final result = drawn(tester);
      await touch.up();
      await tester.pumpAndSettle();
      return result;
    }

    Future<bool> drawnHovered(WidgetTester tester) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(tab(ChatListScope.main)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final result = drawn(tester);
      await mouse.removePointer();
      await tester.pumpAndSettle();
      return result;
    }

    for (final (name, platform, style, held, hovered) in [
      (
        'Android',
        TargetPlatform.android,
        ChatListFilterTabsStyle.android,
        false,
        false,
      ),
      ('iOS', TargetPlatform.iOS, ChatListFilterTabsStyle.iOS, false, false),
      (
        'desktop',
        TargetPlatform.macOS,
        ChatListFilterTabsStyle.desktop,
        true,
        false,
      ),
      (
        'web',
        TargetPlatform.macOS,
        ChatListFilterTabsStyle.webApp,
        false,
        true,
      ),
    ]) {
      testWidgets('$name: ${held ? 'ink' : 'no ink'} under a press, '
          '${hovered ? 'a fill' : 'nothing'} under the mouse', (tester) async {
        await pump(tester, style: style);
        expect(await drawnHeld(tester), held);
        expect(await drawnHovered(tester), hovered);
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets('a host turns the ink on', (tester) async {
      await pump(tester, style: _look.copyWith(press: ChatListTabsPress.ink));
      expect(await drawnHeld(tester), isTrue);
    });

    testWidgets('a tab without ink still takes its tap', (tester) async {
      final rig = await pump(tester);
      await tester.tap(tab(const ChatListScope.filter(_groups)));
      await tester.pumpAndSettle();
      expect(rig.pages.current, const ChatListScope.filter(_groups));
    });
  });

  testWidgets('many tabs: one shown within 21 of the strip\'s edge scrolls '
      '60 past it', (tester) async {
    final rig = await pump(
      tester,
      filters: ChatFilters([
        for (var i = 0; i < 9; i++)
          ChatFilter(
            id: ChatFilterId(20 + i),
            title: 'Folder $i',
            kinds: ChatFilterKinds.groups,
          ),
      ]),
    );
    expect(find.text('All'), findsOneWidget, reason: 'the short name');
    final view = tester.getRect(
      find.descendant(
        of: find.byType(ChatListFilterTabs),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    for (var i = 0; i < 9; i++) {
      final scope = ChatListScope.filter(ChatFilterId(20 + i));
      rig.pages.select(scope);
      await tester.pumpAndSettle();
      final at = tester.getRect(tab(scope));
      expect(at.right, lessThanOrEqualTo(view.right));
      if (i < 8) expect(view.right - at.right, greaterThanOrEqualTo(21));
    }
  });

  group('over the rows', () {
    // The list scrolled under the strip, its first row (a pinned archive
    // row, or a chat) reaching up behind the pill; the strip as painted.
    Future<(ByteData, int, Color, Rect)> paintOver(
      WidgetTester tester, {
      required bool archive,
    }) async {
      final commands = FakeChatListCommands([
        for (var n = 1; n <= 12; n++) chat(n, ago: n),
        if (archive) chat(30, title: 'Old news', folder: ChatFolder.archive),
      ], filters: _filters());
      final pages = ChatListPages(
        create: (scope) =>
            ChatListController(scope: scope, onOpenArchive: () {}),
        filters: commands.data.filters,
      );
      final pager = SwipePagerController();
      addTearDown(() {
        pages.dispose();
        pager.dispose();
        commands.data.dispose();
      });
      commands.data.addFiltersListener(pages.showFilters);
      const boundary = Key('painted');
      await tester.pumpWidget(
        _host(
          RepaintBoundary(
            key: boundary,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ChatListView(
                    dataSource: commands.data,
                    controller: pages.controller,
                    now: () => chatListNow,
                    padding: EdgeInsets.only(top: _look.height),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ChatListFilterTabs(
                    pages: pages,
                    pager: pager,
                    dataSource: commands.data,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await commands.data.load();
      await tester.pumpAndSettle();
      // The rows scrolled up: the first one's top past the strip's top.
      pages.controller.jumpTo(_look.height + 10);
      await tester.pumpAndSettle();
      final first = archive
          ? find.byType(ChatListArchiveCell)
          : find.byKey(ValueKey<Object>(chatId(1)));
      final rect = tester.getRect(first);
      final render = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(boundary),
      );
      final image = await tester.runAsync(render.toImage);
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ImageByteFormat.rawRgba),
      );
      final background = ChromeThemeScope.chatListOf(
        tester.element(find.byType(ChatListView)),
      ).background;
      final width = image!.width;
      image.dispose();
      return (bytes!, width, background, rect);
    }

    // The largest channel distance from the background over [area].
    int farthest((ByteData, int, Color, Rect) painted, Rect area) {
      final (bytes, width, background, _) = painted;
      final want = [
        (background.r * 255).round(),
        (background.g * 255).round(),
        (background.b * 255).round(),
      ];
      var most = 0;
      for (var y = area.top.ceil(); y < area.bottom.floor(); y++) {
        for (var x = area.left.ceil(); x < area.right.floor(); x++) {
          final at = (y * width + x) * 4;
          for (var c = 0; c < 3; c++) {
            most = math.max(most, (bytes.getUint8(at + c) - want[c]).abs());
          }
        }
      }
      return most;
    }

    for (final archive in [true, false]) {
      testWidgets('${archive ? 'a pinned archive row' : 'a row'} scrolled '
          'up: nothing of it read above or beside the pill', (tester) async {
        final painted = await paintOver(tester, archive: archive);
        final (_, _, _, row) = painted;
        // The row is there, behind the whole strip.
        expect(row.top, lessThan(0));
        expect(row.bottom, greaterThan(_look.height));
        expect(find.byKey(ChatListFilterTabs.backdropKey), findsOneWidget);
        final inset = _look.insets.left;
        // Above the pill: the list's background, all but whole.
        expect(
          farthest(painted, Rect.fromLTWH(0, 0, _width, _look.insets.top)),
          lessThanOrEqualTo(26),
        );
        // Beside the pill's upper half: mostly the background.
        for (final side in [
          Rect.fromLTWH(0, 0, inset - 1, 20),
          Rect.fromLTWH(_width - inset + 1, 0, inset - 1, 20),
        ]) {
          expect(farthest(painted, side), lessThanOrEqualTo(70));
        }
      });
    }
  });

  group('a tap', () {
    testWidgets('shows the folder: the pager slides there over 320 ms', (
      tester,
    ) async {
      final rig = await pump(tester);
      await tester.tap(tab(const ChatListScope.filter(_groups)));
      await tester.pump();
      expect(rig.pages.current, const ChatListScope.filter(_groups));
      await tester.pump(const Duration(milliseconds: 160));
      expect(rig.pager.position, inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 200));
      expect(rig.pager.position, 1);
      // The groups only.
      expect(row(1), findsOneWidget);
      expect(row(2), findsNothing);
    });

    testWidgets('a burst of taps during the slide makes one switch', (
      tester,
    ) async {
      final rig = await pump(tester);
      final heard = <ChatListScope>[];
      rig.pages.addCurrentListener(heard.add);
      await tester.tap(tab(const ChatListScope.filter(_groups)));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        await tester.tap(
          tab(
            i.isEven ? const ChatListScope.filter(_unread) : ChatListScope.main,
          ),
        );
      }
      await tester.pumpAndSettle();
      expect(heard, [const ChatListScope.filter(_groups)]);
      expect(rig.pager.page, 1);
    });

    testWidgets('on the tab shown: its list scrolls to the top', (
      tester,
    ) async {
      final rig = await pump(tester);
      var tops = 0;
      rig.pages.controller
        ..correctOffset(120)
        ..addScrollToTopListener(() => tops++);
      await tester.tap(tab(ChatListScope.main));
      await tester.pump();
      expect(tops, 1);
    });
  });

  group('the pager', () {
    Future<void> drag(WidgetTester tester, Offset by) async {
      final gesture = await tester.startGesture(tester.getCenter(row(3)));
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(by / 20);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    }

    testWidgets('change folder: a drag pages, the indicator follows', (
      tester,
    ) async {
      final rig = await pump(tester);
      await drag(tester, const Offset(-300, 0));
      expect(rig.pager.page, 1);
      expect(rig.pages.current, const ChatListScope.filter(_groups));
    });

    testWidgets('pin: the drag is the row\'s, the folder stays', (
      tester,
    ) async {
      final rig = await pump(tester, action: ChatSwipeAction.pin);
      await drag(tester, const Offset(-300, 0));
      expect(rig.pager.page, 0);
      expect(rig.pages.current, ChatListScope.main);
    });

    testWidgets('archive: "All chats" swipes its rows, a folder pages', (
      tester,
    ) async {
      final rig = await pump(tester, action: ChatSwipeAction.archive);
      await drag(tester, const Offset(-300, 0));
      expect(rig.pager.page, 0, reason: 'the row took it');
      rig.pages.selectAt(1);
      await tester.pumpAndSettle();
      await drag(tester, const Offset(-300, 0));
      expect(rig.pager.page, 2);
    });

    testWidgets('a back on a folder shows "All chats"', (tester) async {
      final rig = await pump(tester);
      rig.pages.selectAt(2);
      await tester.pumpAndSettle();
      expect(rig.pages.back(), isTrue);
      await tester.pumpAndSettle();
      expect(rig.pager.page, 0);
    });

    testWidgets('each folder keeps its own offset', (tester) async {
      final rig = await pump(tester);
      rig.pages.controller.correctOffset(0);
      rig.pages.selectAt(1);
      await tester.pumpAndSettle();
      expect(rig.pages.controller.scope, const ChatListScope.filter(_groups));
      expect(
        rig.pages.controllerAt(0).scope,
        ChatListScope.main,
        reason: 'a controller per page',
      );
    });

    testWidgets('an empty folder says so', (tester) async {
      final rig = await pump(
        tester,
        filters: ChatFilters([
          ChatFilter(
            id: _groups,
            title: 'Channels',
            kinds: ChatFilterKinds.channels,
          ),
        ]),
      );
      rig.pages.selectAt(1);
      await tester.pumpAndSettle();
      expect(find.text('No chats found'), findsOneWidget);
      expect(
        find.text('No chats currently belong to this folder.'),
        findsOneWidget,
      );
    });

    testWidgets('keys: Ctrl with a digit shows that folder, with Shift '
        'and an arrow the next', (tester) async {
      final rig = await pump(tester, shortcuts: true);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(rig.pages.index, 2);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(rig.pages.index, 1);
      expect(rig.pager.page, 1);
    });
  });

  group('the menu', () {
    testWidgets('a folder\'s rows; "All chats" edits the folders', (
      tester,
    ) async {
      final rig = await pump(tester);
      await tester.longPress(tab(const ChatListScope.filter(_groups)));
      await tester.pumpAndSettle();
      for (final label in [
        'Reorder',
        'Edit folder',
        'Mute all',
        'Mark all as read',
        'Delete',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      await tester.tap(find.text('Edit folder'));
      await tester.pumpAndSettle();
      expect(rig.edits, [_groups]);
      await tester.longPress(tab(ChatListScope.main));
      await tester.pumpAndSettle();
      expect(find.text('Edit folders'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
      await tester.tap(find.text('Edit folders'));
      await tester.pumpAndSettle();
      expect(rig.edits, [_groups, null]);
    });

    testWidgets('three long presses make one menu', (tester) async {
      await pump(tester);
      // Three fingers held on the tab: three holds in one frame.
      final center = tester.getCenter(tab(const ChatListScope.filter(_groups)));
      final gestures = [
        for (var i = 0; i < 3; i++)
          await tester.startGesture(
            center + Offset(i * 4.0, 0),
            pointer: 7 + i,
          ),
      ];
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Edit folder'), findsOneWidget);
      for (final gesture in gestures) {
        await gesture.up();
      }
    });

    testWidgets('refused while chats are selected', (tester) async {
      final rig = await pump(tester);
      rig.pages.controller.toggle(chatId(1));
      await tester.longPress(tab(const ChatListScope.filter(_groups)));
      await tester.pumpAndSettle();
      expect(find.text('Edit folder'), findsNothing);
    });

    testWidgets('Delete asks first, then deletes', (tester) async {
      final rig = await pump(tester);
      await tester.longPress(tab(const ChatListScope.filter(_groups)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete folder'), findsOneWidget);
      expectChromeText(tester, within: find.byType(ChromeAlert));
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(rig.deletes, [_groups]);
    });
  });

  group('the edit mode', () {
    testWidgets('Reorder: remove marks in place of the counters, a held '
        'tab moves, the order sent at the end', (tester) async {
      final rig = await pump(tester);
      await tester.longPress(tab(const ChatListScope.filter(_groups)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reorder'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(rig.editing.editing, isTrue);
      expect(find.byKey(ChatListFilterTabs.removeKey(_groups)), findsOneWidget);
      // The wiggle turns the folders' tabs.
      expect(
        find.descendant(
          of: tab(const ChatListScope.filter(_groups)),
          matching: find.byType(Transform),
        ),
        findsWidgets,
      );
      final gesture = await tester.startGesture(
        tester.getCenter(tab(const ChatListScope.filter(_groups))),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(rig.editing.edit!.dragged, _groups);
      await gesture.moveTo(
        tester.getCenter(tab(const ChatListScope.filter(_unread))) +
            const Offset(30, 0),
      );
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(rig.editing.edit!.order, [_unread, _groups]);
      expect(rig.editing.finish(), [_unread, _groups]);
      await tester.pumpAndSettle();
      expect(find.byKey(ChatListFilterTabs.removeKey(_groups)), findsNothing);
    });

    testWidgets('no paging, no menu while editing; a tap on the remove '
        'mark asks', (tester) async {
      final rig = await pump(tester);
      rig.editing.enter([_groups, _unread]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(tab(const ChatListScope.filter(_groups)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(rig.pages.current, ChatListScope.main);
      await tester.tap(find.byKey(ChatListFilterTabs.removeKey(_unread)));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Delete folder'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(rig.deletes, isEmpty);
      rig.editing.cancel();
      await tester.pumpAndSettle();
    });
  });
}

// The chrome's scopes above the navigator, so a menu and an alert on the
// overlay find them.
Widget _host(Widget child) => MaterialApp(
  builder: (context, navigator) => ChromeThemeScope(
    palette: const ChromePalette.light(),
    child: ChromeStringsScope(
      strings: ChromeStringsPresets.english,
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(size: const Size(_width, 700), alwaysUse24HourFormat: true),
        child: navigator!,
      ),
    ),
  ),
  home: ChromeTextRoot(
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: _width, height: 700, child: child),
    ),
  ),
);
