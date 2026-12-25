/// The chat list's header in the app: the opaque bar with its title and
/// cells, the search band under it, the folder tabs riding on the band,
/// the band collapsing with the rows (the field fading, the bar's search
/// cell and the shadow coming), the selection taking the bar over, and the
/// tabs' edit mode trading the cells for "Done".
///
/// **Seam:** the app's own initialization with account sync on (the
/// demo's folders), the chat list screen it opens on, a phone held upright
/// (400 by 800).
library;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatListScope;
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_ui/chat_ui.dart' show ChatListFilterTabs, ChatListView;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';

const double _width = 400;
const double _bar = 56;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpList(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(_width, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(start: StartDestination.chatList, softKeyboard: keyboard),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    await _settle(tester);
  }

  Finder row(String id) => find.byKey(ValueKey<Object>(CachedChatId(id)));

  ChatListStrings stringsOf(WidgetTester tester) =>
      ChromeStringsScope.chatListOf(
        tester.element(find.byType(ChatListScreen).first),
      );

  // The tabs' glass pill.
  Rect tabsPill(WidgetTester tester) => tester.getRect(
    find.descendant(
      of: find.byType(ChatListFilterTabs),
      matching: find.byType(GlassSurface),
    ),
  );

  Finder field() => find.byKey(ChatListScreen.searchFieldKey);

  double shadowOf(WidgetTester tester) => tester
      .widget<ChromeHeaderShadow>(find.byKey(ChatListScreen.shadowKey))
      .opacity;

  // The shown page's list.
  Finder list() => find.byType(ChatListView).first;

  group('the motion', () {
    testWidgets('the band follows the rows up to 48; the shadow comes 5 '
        'past that; the search cell once the field has gone', (tester) async {
      final motion = ChatListHeaderMotion(vsync: const TestVSync());
      addTearDown(motion.dispose);
      motion.scrolled(20);
      expect(motion.bandShown, 28);
      expect(motion.fieldOpacity, moreOrLessEquals(28 / 48));
      expect(motion.tabsTop, moreOrLessEquals(28 - 4 * 28 / 48));
      motion.scrolled(53);
      await _run(tester, 400);
      expect(motion.bandShown, 0);
      expect(motion.tabsTop, 0);
      expect(motion.shadow, 0, reason: 'not past the slop yet');
      expect(motion.searchCell, 1);
      motion.scrolled(54);
      await _run(tester, 400);
      expect(motion.shadow, 1);
      motion.scrolled(-30);
      await _run(tester, 400);
      expect(motion.bandShown, 48);
      expect(motion.shadow, 0);
      expect(motion.searchCell, 0);
    });

    testWidgets('the selection collapses what shows of the band and lifts '
        'the rows by as much; the edit mode hides the cells', (tester) async {
      final motion = ChatListHeaderMotion(vsync: const TestVSync());
      addTearDown(motion.dispose);
      motion
        ..scrolled(8)
        ..selecting = true;
      await _run(tester, 250);
      expect(motion.bandShown, 0);
      expect(motion.listShift, 40);
      expect(motion.selectionCells, 1);
      motion
        ..selecting = false
        ..editing = true;
      await _run(tester, 400);
      expect(motion.bandShown, 40);
      expect(motion.listShift, 0);
      expect(motion.cells, 0);
      expect(motion.fieldOpacity, 0);
      expect(motion.done, 1);
    });
  });

  testWidgets('the bar, the band and the tabs sit at their metrics, '
      'in the chrome text', (tester) async {
    await pumpList(tester);
    final strings = stringsOf(tester);

    // The title, 20 medium, 18 in from the start, centred down the bar.
    final title = find.text(strings.header.title);
    expect(tester.getTopLeft(title).dx, 18);
    expect(tester.getCenter(title).dy, moreOrLessEquals(_bar / 2, epsilon: 1));
    expect(tester.widget<Text>(title).style, isNull);
    // The last cell ends 5 from the screen's end.
    expect(
      tester.getRect(find.byKey(ChatListScreen.settingsKey)).right,
      _width - ChatListHeaderMetrics.endInset,
    );
    expect(
      tester.getSize(find.byKey(ChatListScreen.settingsKey)).width,
      ChatListHeaderMetrics.cellExtent,
    );

    // The field: 40 tall, 11 from each side, 2 under the bar.
    expect(
      tester.getRect(field()),
      const Rect.fromLTRB(11, _bar + 2, _width - 11, _bar + 42),
    );
    expect(find.text(strings.header.search), findsOneWidget);

    // The tabs: the strip at the band's bottom less 4, the pill 6.666 in
    // from it and 10.666 from the screen's sides.
    final pill = tabsPill(tester);
    expect(pill.left, moreOrLessEquals(10.666, epsilon: 0.01));
    expect(pill.right, moreOrLessEquals(_width - 10.666, epsilon: 0.01));
    expect(pill.top, moreOrLessEquals(_bar + 44 + 6.666, epsilon: 0.01));

    // The rows start under the band and the tabs' room.
    expect(tester.widget<ChatListView>(list()).padding.top, _bar + 48 + 45);
    // The list knows the band collapses with it: short, it still scrolls
    // the band away.
    expect(
      tester.widget<ChatListView>(list()).collapseExtent,
      ChatListHeaderMetrics.band,
    );
    expect(shadowOf(tester), 0);
    expect(find.byKey(ChatListScreen.searchKey), findsNothing);
    expectChromeText(tester, within: find.byType(ChatListHeaderBar));
    expectChromeText(tester, within: field());
  });

  testWidgets('the band collapses with the rows: the field fades, the tabs '
      'stick under the bar, the search cell and the shadow come; back at '
      'the top they go', (tester) async {
    await pumpList(tester);

    // A little: the field rides up with the rows, and fades.
    final gesture = await tester.startGesture(tester.getCenter(list()));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(0, -10));
      await tester.pump();
    }
    final top = tester.getRect(field()).top;
    expect(top, lessThan(_bar + 2));
    expect(top, greaterThan(_bar + 2 - 48));
    await gesture.up();
    await tester.pump();

    // Far: the band is gone.
    await tester.drag(list(), const Offset(0, -400));
    await _settle(tester);
    expect(field(), findsNothing);
    expect(find.byKey(ChatListScreen.searchKey), findsOneWidget);
    expect(tabsPill(tester).top, moreOrLessEquals(_bar + 6.666, epsilon: 0.01));
    expect(shadowOf(tester), 1);

    // Back at the top.
    await tester.drag(list(), const Offset(0, 1200));
    await _settle(tester);
    expect(field(), findsOneWidget);
    expect(find.byKey(ChatListScreen.searchKey), findsNothing);
    expect(shadowOf(tester), 0);
    expect(
      tabsPill(tester).top,
      moreOrLessEquals(_bar + 44 + 6.666, epsilon: 0.01),
    );
  });

  testWidgets('the selection takes the bar over: the band collapses over '
      '200 ms, the count and the commands; its end brings the band back', (
    tester,
  ) async {
    await pumpList(tester);
    final rowTop = tester.getTopLeft(row('design-review')).dy;
    await tester.longPress(row('design-review'));
    await tester.pump(const Duration(milliseconds: 100));
    // Halfway, the band is on its way.
    expect(field(), findsOneWidget);
    await _settle(tester);
    expect(field(), findsNothing);
    expect(find.byKey(ChatListScreen.selectedCountKey), findsOneWidget);
    expect(tabsPill(tester).top, moreOrLessEquals(_bar + 6.666, epsilon: 0.01));
    // The rows rose with the band.
    expect(tester.getTopLeft(row('design-review')).dy, rowTop - 48);
    expect(
      tester.getSize(find.byKey(ChatListScreen.actionKey('pin'))).width,
      ChatListHeaderMetrics.cellExtent,
    );

    // The system's back, as the close, ends the selection.
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byKey(ChatListScreen.selectedCountKey), findsNothing);
    expect(field(), findsOneWidget);
    expect(tester.getTopLeft(row('design-review')).dy, rowTop);
  });

  testWidgets('the edit mode trades the cells and the field for "DONE"', (
    tester,
  ) async {
    await pumpList(tester);
    final strings = stringsOf(tester).folders;
    await tester.longPress(
      find.byKey(
        ChatListFilterTabs.tabKey(const ChatListScope.filter(ChatFilterId(2))),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text(strings.reorder));
    await _settle(tester);
    expect(find.text(strings.done.toUpperCase()), findsOneWidget);
    expect(find.byKey(ChatListScreen.settingsKey), findsNothing);
    expect(field(), findsNothing);
    expect(
      tester.getRect(find.byKey(ChatListScreen.doneKey)).right,
      _width - ChatListHeaderMetrics.doneEnd,
    );

    await tester.tap(find.byKey(ChatListScreen.doneKey));
    await _settle(tester);
    expect(find.byKey(ChatListScreen.doneKey), findsNothing);
    expect(find.byKey(ChatListScreen.settingsKey), findsOneWidget);
    expect(field(), findsOneWidget);
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

// Runs the animations started since the last frame for [ms].
Future<void> _run(WidgetTester tester, int ms) async {
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}
