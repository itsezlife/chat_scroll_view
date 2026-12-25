/// The popup from a reaction chip: who chose that reaction, nobody else.
///
/// **Seam:** `ReactorsPopup.show` over a `FakeReactorsSource`, and the
/// long press and secondary click of `ReactionChips`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatPreImeBackBinding, ChatPreImeBackClaim, ReactionMessageKind;
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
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

  test('the large picture is over the chip, or over a card above it, inside '
      'the screen, and smaller where the room is', () {
    const style = ReactorsPopupStyle();
    const screen = Size(400, 800);
    const above = Rect.fromLTWH(80, 442, 240, 150);
    for (final (name, picture, card, top, direction, place) in const [
      (
        'over the chip',
        Rect.fromLTWH(108, 300, 20, 20),
        null,
        24.0,
        TextDirection.ltr,
        Rect.fromLTWH(96, 146, 140, 140),
      ),
      (
        'at the start edge',
        Rect.fromLTWH(20, 300, 20, 20),
        null,
        24.0,
        TextDirection.ltr,
        Rect.fromLTWH(24, 146, 140, 140),
      ),
      (
        'at the end edge',
        Rect.fromLTWH(360, 300, 20, 20),
        null,
        24.0,
        TextDirection.ltr,
        Rect.fromLTWH(236, 146, 140, 140),
      ),
      (
        'right to left',
        Rect.fromLTWH(272, 300, 20, 20),
        null,
        24.0,
        TextDirection.rtl,
        Rect.fromLTWH(164, 146, 140, 140),
      ),
      (
        'over the card',
        Rect.fromLTWH(108, 603, 20, 20),
        above,
        24.0,
        TextDirection.ltr,
        Rect.fromLTWH(96, 295, 140, 140),
      ),
      (
        'under a bar',
        Rect.fromLTWH(108, 134, 20, 20),
        null,
        20.0,
        TextDirection.ltr,
        Rect.fromLTWH(96, 20, 100, 100),
      ),
      (
        'without room',
        Rect.fromLTWH(108, 60, 20, 20),
        null,
        20.0,
        TextDirection.ltr,
        null,
      ),
    ]) {
      expect(
        style.pictureRect(
          picture: picture,
          card: card,
          screen: screen,
          top: top,
          textDirection: direction,
        ),
        place,
        reason: name,
      );
    }
  });

  group('behind the popup', () {
    late ReactorsPopupStyle style;
    late bool pushes;
    setUp(() {
      style = const ReactorsPopupStyle();
      pushes = false;
    });

    Future<Rect> open(WidgetTester tester) async {
      hold(4, 2);
      final reactions = counted(4, 2);
      await tester.pumpWidget(
        BackdropSnapshotSource(
          child: reactionHost(
            width: 400,
            ReactionStyleScope(
              style: ReactionStyle(reactorsPopup: style),
              child: Builder(
                builder: (context) => Padding(
                  padding: const EdgeInsets.only(left: 60, top: 250),
                  child: ReactionChips(
                    reactions: reactions,
                    set: reactionSet,
                    kind: ChatKind.group,
                    message: ReactionMessageKind.sticker,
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
                        kind: ChatKind.group,
                      ),
                      reaction: reaction,
                      chip: chip,
                      people: reactorPeople,
                      onOpenUser: (reactor) {
                        opened.add(reactor.user.value);
                        if (!pushes) return;
                        Navigator.of(context)
                            .push(
                              PageRouteBuilder<void>(
                                pageBuilder: (_, _, _) =>
                                    const SizedBox.expand(key: Key('page')),
                              ),
                            )
                            .ignore();
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final at = tester.getRect(chip(thumb));
      await tester.longPress(chip(thumb));
      await tester.pump();
      return at;
    }

    final still = find.byType(BackdropSnapshotView);
    Finder large() => find.byWidgetPredicate(
      (widget) => widget is ReactionPicture && widget.extent > 100,
    );

    testWidgets(
      'a phone blurs the chat, the picture grows out of the chip\'s, and '
      'both go back with the popup',
      (tester) async {
        final at = await open(tester);
        expect(still, findsOneWidget);
        final from = tester.getRect(large());
        expect(from.width, closeTo(20, 1));
        expect(from.center.dy, closeTo(at.center.dy, 1));

        await tester.pumpAndSettle();
        final place = tester.getRect(large());
        expect(place.size, const Size.square(140));
        expect(place.bottom, at.top + 3 - 14);
        expect(place.left, at.left + 8 - 12);
        expectChromeText(tester, within: large());

        // The list fills its card, 8 under the chip, 20 before it.
        final list = tester.getRect(find.byType(ReactorsList));
        expect(list, Rect.fromLTWH(at.left - 20, at.bottom + 8, 240, 200));

        await tester.tapAt(const Offset(390, 590));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.getRect(large()).width, lessThan(140));
        await tester.pumpAndSettle();
        expect(large(), findsNothing);
        expect(still, findsNothing);
        expect(find.byType(ReactorsList), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'a back claimed before the keyboard closes the popup, the next goes to '
      'the panel under it',
      (tester) async {
        addTearDown(ChatPreImeBackBinding.debugReset);
        var panel = 0;
        ChatPreImeBackClaim.push(() async {
          panel++;
          return true;
        });
        await open(tester);
        await tester.pumpAndSettle();
        expect(await ChatPreImeBackBinding.handleNativeBack(), isTrue);
        expect(panel, 0);
        await tester.pump(const Duration(milliseconds: 40));
        expect(find.byType(ReactorsList), findsOneWidget);
        expect(await ChatPreImeBackBinding.handleNativeBack(), isTrue);
        expect(panel, 1);
        await tester.pumpAndSettle();
        expect(find.byType(ReactorsList), findsNothing);
        expect(large(), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'a burst of long presses and presses outside leaves nothing up',
      (tester) async {
        await open(tester);
        for (var i = 0; i < 6; i++) {
          await tester.tapAt(const Offset(390, 590));
          await tester.pump(const Duration(milliseconds: 30));
        }
        await tester.pumpAndSettle();
        expect(still, findsNothing);
        expect(large(), findsNothing);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'a page a person opens has nothing of it left over it',
      (tester) async {
        pushes = true;
        await open(tester);
        await tester.pumpAndSettle();
        await tester.tap(reactorRow(1));
        await tester.pump();
        await tester.pump();
        expect(opened, [1]);
        expect(find.byKey(const Key('page')), findsOneWidget);
        expect(still, findsNothing);
        expect(large(), findsNothing);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'the measures are the host\'s',
      (tester) async {
        style = const ReactorsPopupStyle(pictureExtent: 0, chipGap: 2);
        final at = await open(tester);
        await tester.pumpAndSettle();
        expect(large(), findsNothing);
        expect(tester.getRect(find.byType(ReactorsList)).top, at.bottom + 2);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'Escape closes it, and the page under it stays',
      (tester) async {
        await open(tester);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(ReactorsList), findsNothing);
        expect(find.byType(ReactionChips), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );

    testWidgets(
      'a desktop has nothing behind it',
      (tester) async {
        await open(tester);
        expect(find.byType(ReactorsList), findsOneWidget);
        expect(still, findsNothing);
        expect(large(), findsNothing);
        await tester.pumpAndSettle();
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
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
