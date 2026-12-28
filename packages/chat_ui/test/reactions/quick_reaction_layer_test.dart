import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reaction_support.dart';

void main() {
  late QuickReactionController control;
  late List<(Object, Reaction, Rect)> chosen;
  late List<Reaction> offered;
  var bubbleTaps = 0;
  final scroll = ScrollController();
  tearDownAll(scroll.dispose);

  const bubble = ValueKey('bubble');

  setUp(() {
    chosen = [];
    offered = const [thumb, heart, fire];
    bubbleTaps = 0;
    control = QuickReactionController(
      onChosen: (message, reaction, picture) =>
          chosen.add((message, reaction, picture)),
    );
  });

  Future<TestGesture> pump(WidgetTester tester, {bool enabled = true}) async {
    addTearDown(control.dispose);
    await tester.pumpWidget(
      reactionHost(
        width: 800,
        QuickReactionLayer(
          controller: control,
          set: reactionSet,
          enabled: enabled,
          child: ListView(
            controller: scroll,
            children: [
              const SizedBox(height: 300),
              Align(
                alignment: Alignment.centerLeft,
                child: QuickReactionArea(
                  message: 1,
                  onLeft: false,
                  reactionsOf: () => offered,
                  child: GestureDetector(
                    onTap: () => bubbleTaps++,
                    child: const SizedBox(
                      key: bubble,
                      width: 200,
                      height: 60,
                      child: ColoredBox(color: Color(0xFFCCCCCC)),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    return mouse;
  }

  Finder slot(Reaction reaction) => find.byWidgetPredicate(
    (widget) => widget is ReactionPicture && widget.reaction == reaction,
  );

  Future<void> show(WidgetTester tester, TestGesture mouse) async {
    await mouse.moveTo(tester.getCenter(find.byKey(bubble)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, TestGesture mouse) async {
    await show(tester, mouse);
    await mouse.moveTo(tester.getCenter(slot(thumb)));
    await tester.pump(const Duration(milliseconds: 25));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(control.stage, QuickReactionStage.open);
  }

  final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);

  testWidgets(
    'shows at the corner of the message under the pointer, at two '
    'thirds of its size',
    variant: desktop,
    (tester) async {
      final mouse = await pump(tester);
      expect(slot(thumb), findsNothing);
      await show(tester, mouse);

      final at = tester.getRect(slot(thumb));
      final message = tester.getRect(find.byKey(bubble));
      expect(
        at.center,
        within(distance: 0.5, from: message.bottomRight + const Offset(7, -9)),
      );
      expect(at.width, moreOrLessEquals(22 * 2 / 3, epsilon: 0.1));
      expectChromeText(tester);
    },
  );

  testWidgets(
    'grows into a list, the quick reaction by the pointer',
    variant: desktop,
    (tester) async {
      final mouse = await pump(tester);
      await open(tester, mouse);

      // Upwards, 28 apart.
      expect(
        tester.getCenter(slot(thumb)).dy - tester.getCenter(slot(heart)).dy,
        moreOrLessEquals(28, epsilon: 0.1),
      );
      await mouse.moveTo(tester.getCenter(slot(heart)));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(slot(heart)).width,
        moreOrLessEquals(22 * 1.24, epsilon: 0.1),
      );
    },
  );

  testWidgets('a burst of presses chooses once', variant: desktop, (
    tester,
  ) async {
    final mouse = await pump(tester);
    await open(tester, mouse);
    final at = tester.getCenter(slot(heart));
    await mouse.moveTo(at);
    await tester.pumpAndSettle();
    final picture = tester.getRect(slot(heart));

    for (var i = 0; i < 5; i++) {
      await mouse.down(at);
      await mouse.up();
    }
    expect(chosen, [(1, heart, picture)]);
    await tester.pumpAndSettle();
    expect(slot(heart), findsNothing);
    // Not again under a pointer that has not moved.
    await tester.pump(const Duration(seconds: 1));
    expect(slot(thumb), findsNothing);
  });

  testWidgets('goes when the pointer leaves the list', variant: desktop, (
    tester,
  ) async {
    final mouse = await pump(tester);
    await open(tester, mouse);
    await mouse.moveTo(const Offset(600, 100));
    expect(control.stage, QuickReactionStage.hidden);
    await tester.pumpAndSettle();
    expect(slot(thumb), findsNothing);
  });

  testWidgets('a drag over the chat takes it away', variant: desktop, (
    tester,
  ) async {
    final mouse = await pump(tester);
    await show(tester, mouse);
    final at = tester.getCenter(find.byKey(bubble));
    await mouse.down(at);
    expect(control.stage, QuickReactionStage.shown);
    await mouse.moveTo(at + const Offset(30, 0));
    expect(control.stage, QuickReactionStage.hidden);
    await mouse.up();
    await tester.pumpAndSettle();
  });

  testWidgets('follows its message as the chat scrolls', variant: desktop, (
    tester,
  ) async {
    final mouse = await pump(tester);
    await show(tester, mouse);
    final before = tester.getCenter(slot(thumb));
    scroll.jumpTo(10);
    await tester.pump();
    expect(tester.getCenter(slot(thumb)), before - const Offset(0, 10));
  });

  testWidgets('the wheel turns a long list, not the chat', variant: desktop, (
    tester,
  ) async {
    offered = [for (var i = 0; i < 12; i++) Reaction.emoji('$i')];
    final mouse = await pump(tester);
    await show(tester, mouse);
    await mouse.moveTo(tester.getCenter(slot(const Reaction.emoji('0'))));
    await tester.pump(const Duration(milliseconds: 25));
    await tester.pumpAndSettle();

    await tester.sendEventToBinding(
      PointerScrollEvent(
        device: 1,
        position: tester.getCenter(slot(const Reaction.emoji('0'))),
        scrollDelta: const Offset(0, -40),
      ),
    );
    await tester.pumpAndSettle();
    expect(control.scroll, 40);
    expect(scroll.offset, 0);
  });

  testWidgets('nothing while it is off', variant: desktop, (tester) async {
    final mouse = await pump(tester, enabled: false);
    await show(tester, mouse);
    expect(slot(thumb), findsNothing);
  });

  testWidgets('nothing where nothing is offered', variant: desktop, (
    tester,
  ) async {
    offered = const [];
    final mouse = await pump(tester);
    await show(tester, mouse);
    expect(slot(thumb), findsNothing);
  });

  testWidgets('none on a phone', variant: TargetPlatformVariant.mobile(), (
    tester,
  ) async {
    final mouse = await pump(tester);
    await show(tester, mouse);
    expect(slot(thumb), findsNothing);
    expect(debugDefaultTargetPlatformOverride, isNotNull);
  });
}
