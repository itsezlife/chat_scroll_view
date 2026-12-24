import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reaction_support.dart';

const _message = 7;
const _slot = Rect.fromLTWH(200, 300, 26, 26);

/// A chat of one message, its bubble clipped, with the flight over it.
class _Chat extends StatelessWidget {
  const _Chat({
    required this.flight,
    required this.reactions,
    this.speed = ChromeMotionSpeed.normal,
  });

  final ReactionFlight flight;
  final ValueListenable<MessageReactions?> reactions;
  final ChromeMotionSpeed speed;

  @override
  Widget build(BuildContext context) => reactionHost(
    ChromeMotionScope(
      speed: speed,
      child: ReactionFlightOverlay(
        flight: flight,
        child: ClipRect(
          child: SizedBox(
            width: 120,
            height: 60,
            child: ValueListenableBuilder(
              valueListenable: reactions,
              builder: (context, reactions, _) => switch (reactions) {
                final reactions? => ReactionChips(
                  reactions: reactions,
                  set: reactionSet,
                  kind: ChatKind.group,
                  message: ReactionMessageKind.text,
                  own: false,
                  personBuilder: personDisc,
                  flight: flight,
                  messageId: _message,
                ),
                null => const SizedBox.shrink(),
              },
            ),
          ),
        ),
      ),
    ),
  );
}

MessageReactions _counts(Map<Reaction, (int, bool)> counts) =>
    MessageReactions([
      for (final MapEntry(:key, value: (count, mine)) in counts.entries)
        ReactionCount(key, count: count, chosenOrder: mine ? 0 : null),
    ]);

Finder _pictureOn(Reaction reaction) =>
    find.descendant(of: chip(reaction), matching: find.byType(ReactionPicture));

void main() {
  late ReactionFlight flight;
  late ValueNotifier<MessageReactions?> reactions;

  setUp(() {
    flight = ReactionFlight(set: reactionSet);
    reactions = ValueNotifier(MessageReactions.none);
  });
  tearDown(() {
    flight.dispose();
    reactions.dispose();
  });

  // A group's count, so the chip's content does not depend on who reacted.
  final before = _counts({heart: (4, false)});
  final added = _counts({heart: (4, false), thumb: (1, true)});
  final joined = _counts({heart: (5, true)});

  Future<void> choose(
    WidgetTester tester,
    MessageReactions next,
    Reaction reaction, {
    Rect? origin = _slot,
  }) async {
    reactions.value = next;
    flight.start(_message, reaction, origin: origin);
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets(
    'a phone\'s new chip has no picture until the landing',
    (tester) async {
      reactions.value = before;
      await tester.pumpWidget(_Chat(flight: flight, reactions: reactions));
      await choose(tester, added, thumb);
      expect(_pictureOn(thumb), findsNothing);
      expect(_pictureOn(heart), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 340));
      expect(_pictureOn(thumb), findsNothing);
      await tester.pump(const Duration(milliseconds: 20));
      expect(_pictureOn(thumb), findsOneWidget);
      await close(tester);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'a phone\'s chip that was there keeps its picture',
    (tester) async {
      reactions.value = before;
      await tester.pumpWidget(_Chat(flight: flight, reactions: reactions));
      await choose(tester, joined, heart);
      await tester.pump(const Duration(milliseconds: 100));

      expect(flight.runs.value, hasLength(1));
      expect(_pictureOn(heart), findsOneWidget);
      await close(tester);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'a desktop\'s chip that was there is chosen at the landing',
    (tester) async {
      Color fill() {
        final box = tester.widget<DecoratedBox>(
          find
              .descendant(of: chip(heart), matching: find.byType(DecoratedBox))
              .first,
        );
        return (box.decoration as BoxDecoration).color!;
      }

      reactions.value = before;
      await tester.pumpWidget(_Chat(flight: flight, reactions: reactions));
      final plain = fill();
      await choose(tester, joined, heart);
      await tester.pump(const Duration(milliseconds: 200));
      expect(fill(), plain);
      expect(_pictureOn(heart), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(fill(), isNot(plain));
      await close(tester);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'a desktop\'s new pill grows from a circle',
    (tester) async {
      double pill() => tester
          .getSize(
            find
                .descendant(
                  of: chip(thumb),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          )
          .width;

      reactions.value = before;
      await tester.pumpWidget(_Chat(flight: flight, reactions: reactions));
      await choose(tester, added, thumb);
      final whole = tester.getSize(chip(thumb)).width;
      await tester.pump();
      expect(pill(), 22);
      await tester.pump(const Duration(milliseconds: 150));
      expect(pill(), closeTo((22 + whole) / 2, 0.01));
      await tester.pump(const Duration(milliseconds: 160));
      expect(pill(), whole);
      expect(_pictureOn(thumb), findsOneWidget);
      await close(tester);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  for (final (name, end) in <(String, void Function())>[
    ('a cancel', () => flight.cancel(_message)),
    ('a sent message', () => flight.cancelAll()),
    ('leaving the chat', () => flight.clear()),
    ('a refused choice', () => reactions.value = before),
    ('a removed message', () => reactions.value = null),
  ]) {
    testWidgets(
      'nothing stays hidden after $name',
      (tester) async {
        reactions.value = before;
        await tester.pumpWidget(_Chat(flight: flight, reactions: reactions));
        await choose(tester, added, thumb);
        await tester.pump(const Duration(milliseconds: 100));

        end();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(flight.runs.value, isEmpty);

        reactions.value = added;
        await tester.pump();
        expect(_pictureOn(thumb), findsOneWidget);
        await close(tester);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  }

  testWidgets(
    'it is drawn over a route opened above the chat, unclipped',
    (tester) async {
      reactions.value = before;
      await tester.pumpWidget(_Chat(flight: flight, reactions: reactions));
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      final _ = navigator.push(
        RawDialogRoute<void>(
          pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF000000)),
        ),
      );
      await tester.pumpAndSettle();
      await choose(tester, added, thumb);
      await tester.pump(const Duration(milliseconds: 60));

      final flying = find.byType(Flow);
      expect(flying, findsOneWidget);
      expect(
        find.ancestor(of: flying, matching: find.byType(ClipRect)),
        findsNothing,
      );
      final overlay = tester.widgetList(
        find.descendant(
          of: find.byType(Overlay).first,
          matching: find.byWidgetPredicate(
            (widget) => widget is Flow || widget is ColoredBox,
          ),
        ),
      );
      expect(overlay.last, isA<Flow>());
      expectChromeText(tester, within: flying);
      await close(tester);
      expect(find.byType(Flow), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'with motion off the chip is there at once',
    (tester) async {
      reactions.value = before;
      await tester.pumpWidget(
        _Chat(
          flight: flight,
          reactions: reactions,
          speed: ChromeMotionSpeed.instant,
        ),
      );
      await choose(tester, added, thumb);

      expect(flight.runs.value, isEmpty);
      expect(find.byType(Flow), findsNothing);
      expect(_pictureOn(thumb), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'a picture is out of its slot while it is on its way',
    (tester) async {
      await tester.pumpWidget(
        reactionHost(
          ReactionFlightOverlay(
            flight: flight,
            child: Column(
              children: [
                ReactionFlightOrigin(
                  flight: flight,
                  reaction: thumb,
                  child: const SizedBox.square(key: Key('slot'), dimension: 26),
                ),
                ReactionChips(
                  reactions: added,
                  set: reactionSet,
                  kind: ChatKind.group,
                  message: ReactionMessageKind.text,
                  own: false,
                  personBuilder: personDisc,
                  flight: flight,
                  messageId: _message,
                ),
              ],
            ),
          ),
        ),
      );
      double shown() => tester
          .widget<Opacity>(
            find
                .ancestor(
                  of: find.byKey(const Key('slot')),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity;

      flight.start(_message, thumb, origin: _slot);
      await tester.pump();
      expect(shown(), 1);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pump();
      expect(shown(), 0);
      await tester.pump(const Duration(milliseconds: 360));
      await tester.pump();
      expect(shown(), 1);
      await close(tester);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
