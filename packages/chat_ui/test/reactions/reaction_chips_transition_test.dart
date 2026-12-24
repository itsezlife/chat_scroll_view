/// The row of chips through a change: each part at the start, on the way and
/// at the end, on a phone; one frame on a desktop.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show BoxParentData;
import 'package:flutter_test/flutter_test.dart';

import 'reaction_support.dart';

const _middle = Duration(milliseconds: 60);
const _rest = Duration(milliseconds: 200);

// The change's progress at [_middle].
final double _way = ChatMessageChangeParams.curve.transform(60 / 250);

void main() {
  Future<void> show(
    WidgetTester tester,
    List<ReactionCount> counts, {
    ChatKind kind = ChatKind.channel,
    List<Reactor> recent = const [],
    double width = 300,
    TextDirection direction = TextDirection.ltr,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    bool resizes = false,
    Widget? time,
  }) => tester.pumpWidget(
    reactionHost(
      width: width,
      direction: direction,
      ChromeMotionScope(
        speed: speed,
        child: ReactionChips(
          reactions: MessageReactions(counts, recent: recent),
          set: reactionSet,
          kind: kind,
          message: ReactionMessageKind.text,
          own: false,
          personBuilder: personDisc,
          resizes: resizes,
          time: time,
          onPressed: (_) {},
        ),
      ),
    ),
  );

  // The nearest of the chip's own wrappers above its parts.
  double shownOf(WidgetTester tester, Reaction reaction) => tester
      .widget<FadeTransition>(
        find
            .descendant(
              of: chip(reaction),
              matching: find.byType(FadeTransition),
            )
            .first,
      )
      .opacity
      .value;
  double scaleOf(WidgetTester tester, Reaction reaction) => tester
      .widget<ScaleTransition>(
        find
            .descendant(
              of: chip(reaction),
              matching: find.byType(ScaleTransition),
            )
            .first,
      )
      .scale
      .value;
  // Where the row placed the chip, whatever its scale.
  Rect placeOf(WidgetTester tester, Reaction reaction) {
    final box = tester.renderObject<RenderBox>(chip(reaction));
    return (box.parentData! as BoxParentData).offset & box.size;
  }

  final row = find.byType(ReactionChips);

  testWidgets('a chip appears: half its size and clear, then whole', (
    tester,
  ) async {
    await show(tester, const []);
    expect(tester.getSize(row).height, 0);

    await show(tester, const [ReactionCount(thumb, count: 1)]);
    expect(shownOf(tester, thumb), 0);
    expect(scaleOf(tester, thumb), 0.5);
    expect(placeOf(tester, thumb).size, const Size(52, 26));
    // The bubble around it changes with it: the row is its final size.
    expect(tester.getSize(row).height, 26);

    await tester.pump(_middle);
    expect(shownOf(tester, thumb), moreOrLessEquals(_way, epsilon: 1e-3));
    expect(
      scaleOf(tester, thumb),
      moreOrLessEquals(0.5 + _way / 2, epsilon: 1e-3),
    );

    await tester.pump(_rest);
    expect(shownOf(tester, thumb), 1);
    expect(scaleOf(tester, thumb), 1);
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a chip leaves where it was while the next takes its place, and '
      'takes no press', (tester) async {
    await show(tester, const [
      ReactionCount(thumb, count: 2),
      ReactionCount(heart, count: 1),
    ]);
    final first = placeOf(tester, thumb);
    final second = placeOf(tester, heart);

    await show(tester, const [ReactionCount(heart, count: 1)]);
    expect(placeOf(tester, thumb), first);
    expect(placeOf(tester, heart), second);
    expect(shownOf(tester, thumb), 1);
    expect(
      tester.getSemantics(chip(thumb)),
      isNot(isSemantics(hasTapAction: true)),
    );

    await tester.pump(_middle);
    expect(placeOf(tester, thumb), first);
    expect(shownOf(tester, thumb), moreOrLessEquals(1 - _way, epsilon: 1e-3));
    expect(
      placeOf(tester, heart).left,
      moreOrLessEquals(
        second.left + (first.left - second.left) * _way,
        epsilon: 0.1,
      ),
    );

    await tester.pump(_rest);
    await tester.pump();
    expect(chip(thumb), findsNothing);
    expect(placeOf(tester, heart), first);
  });

  testWidgets('the last chip leaves a row that takes no room', (tester) async {
    await show(tester, const [ReactionCount(thumb, count: 1)]);
    await show(tester, const []);
    expect(tester.getSize(row).height, 0);
    await tester.pump(_middle);
    expect(shownOf(tester, thumb), inExclusiveRange(0, 1));
    await tester.pump(_rest);
    await tester.pump();
    expect(chip(thumb), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a chip widens to its new count', (tester) async {
    await show(tester, const [ReactionCount(thumb, count: 9)]);
    expect(placeOf(tester, thumb).width, 52);
    await show(tester, const [ReactionCount(thumb, count: 10)]);
    expect(placeOf(tester, thumb).width, 52);
    await tester.pump(_middle);
    expect(
      placeOf(tester, thumb).width,
      moreOrLessEquals(52 + 12 * _way, epsilon: 0.1),
    );
    await tester.pump(_rest);
    expect(placeOf(tester, thumb).width, 64);
  });

  testWidgets('the chosen colours blend in', (tester) async {
    final colors = ReactionChipTokens.day.phone.incoming;
    Color fill() =>
        (tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: chip(thumb),
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration)
            .color!;
    await show(tester, const [ReactionCount(thumb, count: 1)]);
    await show(tester, const [ReactionCount(thumb, count: 2, chosenOrder: 0)]);
    expect(fill(), colors.fill);
    await tester.pump(_middle);
    expect(
      fill(),
      isSameColorAs(
        Color.lerp(colors.fill, colors.chosenFill, _way)!,
        threshold: 0.01,
      ),
    );
    await tester.pump(_rest);
    expect(fill(), colors.chosenFill);
  });

  testWidgets('a count rolls on after the row is still; a jump past 99 is at '
      'once', (tester) async {
    await show(tester, const [ReactionCount(thumb, count: 1)]);
    await show(tester, const [ReactionCount(thumb, count: 2)]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump(const Duration(milliseconds: 140));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);

    await show(tester, const [ReactionCount(thumb, count: 102)]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets("a group's fourth reaction turns pictures into counts", (
    tester,
  ) async {
    Finder person(int user) => find.descendant(
      of: chip(thumb),
      matching: find.byKey(ValueKey(ReactionChipPerson.member(UserId(user)))),
    );
    double personShown(int user) => tester
        .widget<FadeTransition>(
          find
              .descendant(
                of: person(user).first,
                matching: find.byType(FadeTransition),
              )
              .first,
        )
        .opacity
        .value;
    ChromeCounterBadge badge() => tester.widget(
      find.descendant(
        of: chip(thumb),
        matching: find.byType(ChromeCounterBadge),
      ),
    );

    await show(
      tester,
      kind: ChatKind.group,
      const [ReactionCount(thumb, count: 3)],
      recent: [for (var user = 2; user <= 4; user++) reactor(user, thumb)],
    );
    expect(personShown(2), 1);
    expect(badge().count, 0);

    await show(
      tester,
      kind: ChatKind.group,
      const [ReactionCount(thumb, count: 4)],
      recent: [for (var user = 3; user <= 5; user++) reactor(user, thumb)],
    );
    expect(personShown(2), 1);
    expect(badge().count, 4);
    await tester.pump(_middle);
    expect(personShown(2), moreOrLessEquals(1 - _way, epsilon: 1e-3));
    await tester.pump(_rest);
    await tester.pumpAndSettle();
    expect(person(3), findsNothing);
    expect(placeOf(tester, thumb).width, 52);
  });

  testWidgets('a second change goes on from what is drawn', (tester) async {
    await show(tester, const []);
    await show(tester, const [ReactionCount(thumb, count: 1)]);
    await tester.pump(_middle);
    final shown = shownOf(tester, thumb);

    await show(tester, const []);
    expect(shownOf(tester, thumb), shown);
    await tester.pump(const Duration(milliseconds: 10));
    expect(shownOf(tester, thumb), lessThanOrEqualTo(shown));

    await show(tester, const [ReactionCount(thumb, count: 1)]);
    expect(shownOf(tester, thumb), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(shownOf(tester, thumb), 1);
  });

  testWidgets('a tie keeps the drawn place, a lead takes it', (tester) async {
    await show(tester, const [
      ReactionCount(thumb, count: 2),
      ReactionCount(heart, count: 1),
    ]);
    final first = placeOf(tester, thumb);

    await show(tester, const [
      ReactionCount(heart, count: 2),
      ReactionCount(thumb, count: 2),
    ]);
    await tester.pumpAndSettle();
    expect(placeOf(tester, thumb), first);

    await show(tester, const [
      ReactionCount(heart, count: 3),
      ReactionCount(thumb, count: 2),
    ]);
    expect(placeOf(tester, thumb), first);
    await tester.pumpAndSettle();
    expect(placeOf(tester, heart), first);
  });

  for (final direction in TextDirection.values)
    testWidgets('a row that resizes goes to its new height with its time, '
        '${direction.name}', (tester) async {
      const time = SizedBox(key: ValueKey('time'), width: 40, height: 12);
      Rect timeIn() => tester
          .getRect(find.byKey(const ValueKey('time')))
          .shift(-tester.getTopLeft(row));
      Future<void> of(int chips) => show(
        tester,
        [
          for (final reaction in [thumb, heart, fire].take(chips))
            ReactionCount(reaction, count: 1),
        ],
        width: 110,
        resizes: true,
        time: time,
        direction: direction,
      );
      await of(2);
      final before = tester.getSize(row).height;
      final timeBefore = timeIn();
      await of(3);
      expect(tester.getSize(row).height, before);
      expect(timeIn().top, timeBefore.top);
      await tester.pump(_middle);
      expect(tester.getSize(row).height, inExclusiveRange(before, before + 30));
      await tester.pump(_rest);
      expect(tester.getSize(row).height, greaterThan(before));
      expect(timeIn().bottom, tester.getSize(row).height);

      await of(0);
      expect(tester.getSize(row).height, greaterThan(before));
      await tester.pumpAndSettle();
      expect(tester.getSize(row).height, 0);
    });

  testWidgets('a pressed chip gives, a released one comes back', (
    tester,
  ) async {
    await show(tester, const [ReactionCount(thumb, count: 1)]);
    final ink = tester.widget<ChromeInk>(
      find.descendant(of: chip(thumb), matching: find.byType(ChromeInk)),
    );
    expect(ink.scale!.pressedScale(52), 0.9);
  });

  testWidgets('a burst of changes settles on the last', (tester) async {
    for (var i = 0; i < 20; i++) {
      await show(tester, [
        if (i.isEven) const ReactionCount(thumb, count: 1),
        ReactionCount(heart, count: 1 + i),
      ]);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(chip(thumb), findsNothing);
    expect(placeOf(tester, heart).left, -2);
    expect(tester.takeException(), isNull);
  });

  Future<void> expectOneFrame(
    WidgetTester tester,
    ChromeMotionSpeed speed,
  ) async {
    await show(tester, speed: speed, const [ReactionCount(thumb, count: 2)]);
    await show(tester, speed: speed, const [
      ReactionCount(heart, count: 3, chosenOrder: 0),
    ]);
    expect(chip(thumb), findsNothing);
    expect(shownOf(tester, heart), 1);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  }

  testWidgets(
    'on a desktop a change is one frame',
    (tester) => expectOneFrame(tester, ChromeMotionSpeed.normal),
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'under an instant speed a change is one frame',
    (tester) => expectOneFrame(tester, ChromeMotionSpeed.instant),
  );
}
