/// The popup from a reaction chip: who chose that reaction, nobody else.
///
/// **Seam:** `ReactorsPopup.show` over a `FakeReactorsSource`, and the
/// long press and secondary click of `ReactionChips`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ReactionMessageKind;
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reaction_support.dart';

const _chat = CachedChatId('c1');

void main() {
  late FakeReactorsSource source;
  late List<int> opened;

  setUp(() {
    source = FakeReactorsSource({});
    opened = [];
  });

  Future<void> show(
    WidgetTester tester,
    MessageReactions reactions, {
    ChatKind kind = ChatKind.group,
  }) => tester.pumpWidget(
    reactionHost(
      Builder(
        builder: (context) => ReactionChips(
          reactions: reactions,
          set: reactionSet,
          kind: kind,
          message: ReactionMessageKind.text,
          own: false,
          personBuilder: personDisc,
          onPressed: (_) {},
          onLongPress: (reaction, chip) => ReactorsPopup.show(
            context,
            reactors: MessageReactors(
              source: source,
              chat: _chat,
              message: 1,
              reactions: reactions,
              kind: kind,
            ),
            reaction: reaction,
            chip: chip,
            people: reactorPeople,
            onOpenUser: (reactor) => opened.add(reactor.user.value),
          ),
        ),
      ),
    ),
  );

  void hold(int thumbs, int hearts) => source.reactors[(_chat, 1)] = [
    for (var i = 0; i < thumbs; i++) reactor(i + 1, thumb),
    for (var i = 0; i < hearts; i++) reactor(i + 101, heart),
  ];

  MessageReactions counted(int thumbs, int hearts, {bool canSee = true}) =>
      MessageReactions([
        ReactionCount(thumb, count: thumbs),
        ReactionCount(heart, count: hearts),
      ], canSeeList: canSee);

  testWidgets('a long press on a chip lists who chose it alone, and a press '
      'on one closes the popup and tells the host once', (tester) async {
    hold(4, 2);
    await show(tester, counted(4, 2));
    await tester.longPress(chip(heart));
    await tester.pumpAndSettle();
    expect(source.requests.single.only, heart);
    expect(reactorRow(101), findsOneWidget);
    expect(reactorRow(102), findsOneWidget);
    expect(reactorRow(1), findsNothing);
    expect(find.byType(ReactorRow), findsNWidgets(2));
    expectChromeText(tester, within: find.byType(ReactorsList));

    await tester.tap(reactorRow(101));
    await tester.tap(reactorRow(101), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(opened, [101]);
    expect(find.byType(ReactorsList), findsNothing);
  });

  testWidgets('nothing opens on a chip whose reactors are not readable', (
    tester,
  ) async {
    hold(4, 2);
    await show(tester, counted(4, 2, canSee: false));
    await tester.longPress(chip(heart));
    await tester.pumpAndSettle();
    expect(find.byType(ReactorsList), findsNothing);
    expect(source.requests, isEmpty);
  });

  testWidgets('the popup is in place while its first page is on the way, and '
      'asks again at a press when it failed', (tester) async {
    hold(4, 2);
    source.pause();
    await show(tester, counted(4, 2));
    await tester.longPress(chip(thumb));
    await tester.pumpAndSettle();
    final waiting = tester.getRect(find.byType(ReactorsList));
    expect(waiting.size, const Size(240, 200));
    expect(find.byType(ReactorRow), findsNothing);

    source
      ..unreachable = true
      ..resume();
    await tester.pumpAndSettle();
    final retry = find.text(ChromeStringsPresets.english.reaction.loadFailed);
    expect(retry, findsOneWidget);
    source.unreachable = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.byType(ReactorRow), findsNWidgets(4));
    expect(tester.getRect(find.byType(ReactorsList)), waiting);
  });

  testWidgets('a long list asks for its next page as it is scrolled', (
    tester,
  ) async {
    hold(80, 1);
    await show(tester, counted(80, 1));
    await tester.longPress(chip(thumb));
    await tester.pumpAndSettle();
    expect(source.requests, hasLength(1));
    await tester.fling(find.byType(ListView), const Offset(0, -2000), 8000);
    await tester.pumpAndSettle();
    await tester.fling(find.byType(ListView), const Offset(0, -4000), 9000);
    await tester.pumpAndSettle();
    expect(source.requests.map((r) => r.cursor), [null, '50']);
    expect(reactorRow(80), findsOneWidget);
  });

  testWidgets(
    'a secondary click opens it too, once',
    (tester) async {
      hold(4, 2);
      await show(tester, counted(4, 2));
      Future<void> click() => tester.tap(
        chip(heart),
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
        warnIfMissed: false,
      );
      await click();
      await tester.pumpAndSettle();
      expect(find.byType(ReactorsList), findsOneWidget);
      expect(reactorRow(101), findsOneWidget);
      // Outside the popup a press only closes it.
      await click();
      await tester.pumpAndSettle();
      expect(find.byType(ReactorsList), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
