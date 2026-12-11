import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

const _typing = ChatActivityLabel(
  'typing',
  indicator: SendActionAnimation.dots,
);

Widget _swap({Widget? activity, Object? message = 1}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 200,
      child: ChatListPreviewSwap(
        preview: const Text('hello'),
        activity: activity,
        message: message,
      ),
    ),
  ),
);

const _activity = Text('typing');

Opacity _opacityOf(WidgetTester tester, String text) => tester.widget<Opacity>(
  find.ancestor(of: find.text(text), matching: find.byType(Opacity)).first,
);

double _yOf(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

void main() {
  group('the preview swap', () {
    testWidgets('the first build shows the state as it is', (tester) async {
      await tester.pumpWidget(_swap(activity: _activity));
      expect(_opacityOf(tester, 'typing').opacity, 1);
      expect(_opacityOf(tester, 'hello').opacity, 0);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('an activity pushes the preview up and rises from below, '
        'linear over 200, 14 each way', (tester) async {
      await tester.pumpWidget(_swap());
      final top = _yOf(tester, 'hello');
      await tester.pumpWidget(_swap(activity: _activity));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_yOf(tester, 'hello'), top - 7);
      expect(_yOf(tester, 'typing'), top + 7);
      expect(_opacityOf(tester, 'hello').opacity, 0.5);
      expect(_opacityOf(tester, 'typing').opacity, 0.5);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_yOf(tester, 'typing'), top);
      expect(_opacityOf(tester, 'hello').opacity, 0);
    });

    testWidgets('ending alone, it waits 100 for a message, then goes back '
        'down', (tester) async {
      await tester.pumpWidget(_swap(activity: _activity));
      final top = _yOf(tester, 'typing');
      await tester.pumpWidget(_swap());
      await tester.pump(const Duration(milliseconds: 99));
      expect(_opacityOf(tester, 'typing').opacity, 1);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_yOf(tester, 'typing'), top + 7);
      expect(_yOf(tester, 'hello'), top - 7);
      await tester.pumpAndSettle();
      expect(find.text('typing'), findsNothing);
    });

    testWidgets('a message that ends it pushes it up, the preview rising', (
      tester,
    ) async {
      await tester.pumpWidget(_swap(activity: _activity));
      final top = _yOf(tester, 'typing');
      await tester.pumpWidget(_swap());
      // The message lands within the wait.
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pumpWidget(_swap(message: 2));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_yOf(tester, 'typing'), top - 7);
      expect(_yOf(tester, 'hello'), top + 7);
      await tester.pumpAndSettle();
    });

    testWidgets('an activity and its ending message together', (tester) async {
      await tester.pumpWidget(_swap(activity: _activity));
      final top = _yOf(tester, 'typing');
      await tester.pumpWidget(_swap(message: 2));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_yOf(tester, 'typing'), top - 7);
      await tester.pumpAndSettle();
    });

    testWidgets('an activity coming back within the wait stays', (
      tester,
    ) async {
      await tester.pumpWidget(_swap(activity: _activity));
      await tester.pumpWidget(_swap());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(_swap(activity: _activity));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_opacityOf(tester, 'typing').opacity, 1);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('the online dot', () {
    Widget dot({required bool online, bool rtl = false}) => ChromeThemeScope(
      palette: const ChromePalette.light(),
      child: Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: ChatListOnlineDot(
            online: online,
            child: const SizedBox.square(dimension: 52),
          ),
        ),
      ),
    );

    Finder painted() => find.descendant(
      of: find.byType(ChatListOnlineDot),
      matching: find.byType(CustomPaint),
    );

    testWidgets('a ring of 7 in the background round a dot of 5, 6 in and '
        '8 up', (tester) async {
      await tester.pumpWidget(dot(online: true));
      expect(tester.hasRunningAnimations, isFalse);
      final tokens = ChatListTokens.android;
      expect(
        painted(),
        paints
          ..circle(x: 46, y: 44, radius: 7, color: tokens.onlineRing)
          ..circle(x: 46, y: 44, radius: 5, color: tokens.onlineDot),
      );
    });

    testWidgets('mirrored in a right-to-left row', (tester) async {
      await tester.pumpWidget(dot(online: true, rtl: true));
      expect(painted(), paints..circle(x: 6, y: 44, radius: 7));
    });

    testWidgets('grows and shrinks linearly over 150', (tester) async {
      await tester.pumpWidget(dot(online: false));
      expect(painted(), isNot(paints..circle()));
      await tester.pumpWidget(dot(online: true));
      await tester.pump(const Duration(milliseconds: 75));
      expect(
        painted(),
        paints
          ..circle(radius: 3.5)
          ..circle(radius: 2.5),
      );
      await tester.pump(const Duration(milliseconds: 75));
      expect(painted(), paints..circle(radius: 7));
      await tester.pumpWidget(dot(online: false));
      await tester.pump(const Duration(milliseconds: 150));
      expect(painted(), isNot(paints..circle()));
    });
  });

  group('a row with presence', () {
    Future<void> pumpRow(
      WidgetTester tester, {
      ChatActivityLabel? activity,
      bool? online,
      TextDirection direction = TextDirection.ltr,
    }) => tester.pumpWidget(
      chatListHost(
        Directionality(
          textDirection: direction,
          child: ChatListRowCell(
            row: ChatListRow.of(chat(1, title: 'Anna', preview: 'hello')),
            now: chatListNow,
            activity: activity,
            online: online,
          ),
        ),
        height: 80,
      ),
    );

    testWidgets('reads the send action in place of the preview, and online '
        'after the title', (tester) async {
      await pumpRow(tester, activity: _typing, online: true);
      final label = tester
          .getSemantics(find.byType(ChatListCell))
          .getSemanticsData()
          .label;
      expect(label, startsWith('Anna, Online, typing'));
      expect(label, isNot(contains('hello')));
      expectChromeText(tester, within: find.byType(ChatListRowCell));
    });

    testWidgets('draws the action in the activity colour, its mark 3 '
        'before the words', (tester) async {
      await pumpRow(tester, activity: _typing);
      final words = tester.widget<Text>(find.text('typing'));
      expect(words.style!.color, ChatListTokens.android.activity);
      final mark = tester.getRect(find.byType(SendActionIndicator));
      expect(tester.getTopLeft(find.text('typing')).dx - mark.right, 3);
      // The mark's 18 slot starts at the line's top: where the preview's
      // words start.
      expect(mark.top, tester.getTopLeft(find.text('typing')).dy);
    });

    testWidgets('without presence the row reads as before', (tester) async {
      await pumpRow(tester);
      expect(find.byType(ChatListOnlineDot), findsNothing);
      expect(
        tester.getSemantics(find.byType(ChatListCell)).getSemanticsData().label,
        startsWith('Anna, hello'),
      );
    });

    testWidgets('the selection check is drawn over the online dot', (
      tester,
    ) async {
      await tester.pumpWidget(
        chatListHost(
          ChatListRowCell(
            row: ChatListRow.of(chat(1, title: 'Anna', preview: 'hello')),
            now: chatListNow,
            online: true,
            selected: true,
          ),
          height: 80,
        ),
      );
      await tester.pumpAndSettle();
      // The dot sits inside the check's child, so the check paints after it.
      expect(
        find.descendant(
          of: find.byType(ChatListSelectedCheck),
          matching: find.byType(ChatListOnlineDot),
        ),
        findsOneWidget,
      );
    });
  });
}
