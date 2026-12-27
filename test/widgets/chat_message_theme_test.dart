import 'package:chat_scroll_view/src/chat_widgets/chat_message_theme.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_scroll_theme.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_selection_chrome.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_selection_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChatMessageThemeData metrics', () {
    const layout = ChatMessageThemeData.fallback;

    test('columnWidth caps at contentMaxWidth', () {
      expect(layout.columnWidth(300), 300);
      expect(layout.columnWidth(1200), layout.contentMaxWidth);
    });

    test('innerWidth subtracts horizontal padding', () {
      expect(
        layout.innerWidth(layout.contentMaxWidth),
        layout.contentMaxWidth - layout.padding.horizontal,
      );
    });

    test(
      'bubbleCap subtracts the avatar gutter and caps at bubbleMaxWidth',
      () {
        const tokens = ChatMessageThemeData(
          contentMaxWidth: 800,
          bubbleMaxWidth: 480,
          padding: EdgeInsets.symmetric(horizontal: 12),
          avatarSize: 32,
          avatarGap: 8,
        );
        expect(tokens.bubbleCap(400, hasAvatarGutter: false), 376);
        expect(tokens.bubbleCap(400, hasAvatarGutter: true), 336);
        expect(tokens.bubbleCap(1200, hasAvatarGutter: false), 480);
      },
    );

    test('gutter fits when the remainder covers row padding', () {
      expect(
        layout.selectionGutterFits(viewportWidth: 400, slotWidth: 44),
        isTrue,
      );
      expect(
        layout.selectionGutterFits(viewportWidth: 60, slotWidth: 44),
        isFalse,
      );
      expect(
        layout.selectionGutterFits(viewportWidth: 40, slotWidth: 44),
        isFalse,
      );
    });

    test('columnAlignment follows placement on a wide viewport', () {
      expect(
        layout.columnAlignment(viewportWidth: 1200, outgoing: true),
        AlignmentDirectional.centerStart,
      );
      expect(
        layout.columnAlignment(viewportWidth: 400, outgoing: true),
        AlignmentDirectional.centerEnd,
      );
      expect(
        layout.columnAlignment(viewportWidth: 400, outgoing: false),
        AlignmentDirectional.centerStart,
      );
    });

    test('run spacing defaults split runGap top and bottom', () {
      expect(layout.padding.top, 8);
      expect(layout.padding.bottom, 2);
      expect(layout.runGap, 2);
      expect(layout.topInset(isFirstInRun: true), 8);
      expect(layout.topInset(isFirstInRun: false), 1);
      expect(layout.bottomInset(isLastInRun: true), 2);
      expect(layout.bottomInset(isLastInRun: false), 1);
    });
  });

  group('DefaultSelectionChrome gutter', () {
    const slot = ChatSelectionMetrics.slotWidth;

    ChatSelectionChromeState stateAt(double mode, {bool stays = false}) =>
        ChatSelectionChromeState(
          id: 1,
          modeProgress: mode,
          selectProgress: 1,
          isSelectionMode: mode > 0,
          isSelected: true,
          showsCheck: true,
          staysInPlace: stays,
          onTap: () {},
          onLongPress: () {},
        );

    Widget app({
      required double mode,
      required Widget child,
      double width = 400,
      bool stays = false,
      TextDirection direction = TextDirection.ltr,
    }) => MaterialApp(
      home: ChatScrollTheme(
        data: const ChatScrollThemeData(),
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: width,
            height: 80,
            child: Directionality(
              textDirection: direction,
              child: DefaultSelectionChrome(
                state: stateAt(mode, stays: stays),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );

    double dx(WidgetTester tester, String text) {
      final textBox = tester.renderObject<RenderBox>(find.text(text));
      final chrome = tester.renderObject<RenderBox>(
        find.byType(DefaultSelectionChrome),
      );
      return textBox.localToGlobal(Offset.zero).dx -
          chrome.localToGlobal(Offset.zero).dx;
    }

    testWidgets('start-aligned body shifts with the sliding check', (
      tester,
    ) async {
      const child = Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(width: 80, height: 20, child: Text('in')),
      );
      await tester.pumpWidget(app(mode: 0, child: child));
      final closed = dx(tester, 'in');
      await tester.pumpWidget(app(mode: 1, child: child));
      expect(dx(tester, 'in') - closed, closeTo(slot, 0.5));
      expect(
        find.byKey(const ValueKey<String>('chatSelectionCheck')),
        findsOneWidget,
      );
    });

    testWidgets('a row that stays is where it was, the check beside it', (
      tester,
    ) async {
      for (final width in [80.0, 380.0]) {
        final child = Align(
          alignment: Alignment.centerRight,
          child: SizedBox(width: width, height: 20, child: const Text('out')),
        );
        await tester.pumpWidget(app(mode: 0, stays: true, child: child));
        final closed = dx(tester, 'out');
        await tester.pumpWidget(app(mode: 1, stays: true, child: child));
        expect(dx(tester, 'out'), closed);
        expect(
          find.byKey(const ValueKey<String>('chatSelectionCheck')),
          findsOneWidget,
        );
      }
    });

    testWidgets('in one column for all every row moves', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(900, 600);
      addTearDown(tester.view.reset);
      const child = Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(width: 80, height: 20, child: Text('out')),
      );
      await tester.pumpWidget(
        app(mode: 0, stays: true, width: 800, child: child),
      );
      final closed = dx(tester, 'out');
      await tester.pumpWidget(
        app(mode: 1, stays: true, width: 800, child: child),
      );
      expect(dx(tester, 'out'), closed + slot);
    });

    for (final direction in TextDirection.values) {
      for (final stays in [false, true]) {
        testWidgets('${direction.name}, ${stays ? 'stays' : 'moves'}: the body '
            'is laid out once for the whole motion', (tester) async {
          final body = _Counted();
          final way = switch ((stays, direction)) {
            (true, _) => 0.0,
            (false, TextDirection.ltr) => slot,
            (false, TextDirection.rtl) => -slot,
          };
          RenderBox? box;
          for (final mode in [0.0, 0.3, 0.7, 1.0, 0.4, 0.0]) {
            await tester.pumpWidget(
              app(mode: mode, stays: stays, direction: direction, child: body),
            );
            final now = tester.renderObject<_RenderCounted>(
              find.byType(_Counted),
            );
            box ??= now;
            expect(now, same(box), reason: 'the same element at $mode');
            expect(now.layouts, 1, reason: '$mode');
            expect(now.size.width, 400);
            final chrome = tester.getTopLeft(
              find.byType(DefaultSelectionChrome),
            );
            expect(
              now.localToGlobal(Offset.zero).dx - chrome.dx,
              moreOrLessEquals(way * mode),
            );
          }
        });
      }
    }

    testWidgets('a moved body answers where it is drawn', (tester) async {
      var taps = 0;
      final child = Align(
        alignment: Alignment.centerLeft,
        child: GestureDetector(
          onTap: () => taps++,
          child: const ColoredBox(
            color: Color(0xFF000000),
            child: SizedBox(width: 80, height: 20),
          ),
        ),
      );
      await tester.pumpWidget(app(mode: 1, child: child));
      final row = tester.getRect(find.byType(DefaultSelectionChrome));
      await tester.tapAt(row.centerLeft + const Offset(slot + 78, 0));
      expect(taps, 1);
      await tester.tapAt(row.centerLeft + const Offset(slot - 4, 0));
      expect(taps, 1);
    });

    testWidgets(
      'neither moves nor shows a check where the gutter would not fit',
      (tester) async {
        const child = Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(width: 40, height: 20, child: Text('in')),
        );
        await tester.pumpWidget(app(mode: 0, width: 50, child: child));
        final closed = dx(tester, 'in');
        await tester.pumpWidget(app(mode: 1, width: 50, child: child));
        expect(dx(tester, 'in'), closeTo(closed, 0.5));
        expect(
          find.byKey(const ValueKey<String>('chatSelectionCheck')),
          findsNothing,
        );
      },
    );

    testWidgets('selected tint is painted outside the checkbox ClipRect', (
      tester,
    ) async {
      const child = SizedBox(width: 80, height: 20, child: Text('row'));
      await tester.pumpWidget(app(mode: 1, child: child));

      final tintFinder = find.byKey(
        const ValueKey<String>('chatSelectionTint'),
      );
      expect(tintFinder, findsOneWidget);

      // Tint must not be a descendant of ClipRect — that hard-clip was
      // cutting AA edges and opening seams between abutting selected rows.
      expect(
        find.descendant(of: find.byType(ClipRect), matching: tintFinder),
        findsNothing,
      );

      final tint = tester.renderObject<RenderBox>(tintFinder);
      final chrome = tester.renderObject<RenderBox>(
        find.byType(DefaultSelectionChrome),
      );
      expect(tint.size, chrome.size);
      expect(
        tint.localToGlobal(Offset.zero),
        chrome.localToGlobal(Offset.zero),
      );
    });
  });
}

class _Counted extends LeafRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCounted();
}

class _RenderCounted extends RenderBox {
  int layouts = 0;

  @override
  void performLayout() {
    layouts++;
    size = constraints.constrain(const Size(double.infinity, 40));
  }
}
