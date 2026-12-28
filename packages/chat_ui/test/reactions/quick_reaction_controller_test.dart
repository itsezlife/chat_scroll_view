import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _bubble = Size(200, 60);
const _bounds = Rect.fromLTWH(-20, -300, 600, 800);
const _inside = Offset(50, 20);

QuickReactionSpot _spot({
  Object message = 1,
  Size bubble = _bubble,
  Rect bounds = _bounds,
  bool onLeft = false,
  int count = 3,
}) => QuickReactionSpot(
  message: message,
  bubble: bubble,
  bounds: bounds,
  onLeft: onLeft,
  reactions: [for (var i = 0; i < count; i++) Reaction.emoji('$i')],
);

Duration _ms(int value) => Duration(milliseconds: value);

void main() {
  late QuickReactionController control;
  late List<(Object, Reaction)> chosen;

  setUp(() {
    chosen = [];
    control = QuickReactionController(
      onChosen: (message, reaction, _) => chosen.add((message, reaction)),
    );
  });
  tearDown(() => control.dispose());

  Future<void> show(WidgetTester tester, [QuickReactionSpot? spot]) async {
    control.pointerAt(spot ?? _spot(), _inside);
    await tester.pump(_ms(300));
  }

  // The control rests at x 189..225, y 35..67.
  const on = Offset(210, 50);

  Future<void> open(WidgetTester tester, [QuickReactionSpot? spot]) async {
    await show(tester, spot);
    control.pointerAt(spot ?? _spot(), on);
    await tester.pump(_ms(25));
    expect(control.stage, QuickReactionStage.open);
  }

  testWidgets('shows once the pointer rests 300 ms in a message', (
    tester,
  ) async {
    control.pointerAt(_spot(), _inside);
    await tester.pump(_ms(299));
    control.pointerAt(_spot(), _inside + const Offset(1, 0));
    await tester.pump(_ms(299));
    expect(control.stage, QuickReactionStage.hidden);
    await tester.pump(_ms(1));
    expect(control.stage, QuickReactionStage.shown);
    expect(control.resting, const Rect.fromLTWH(189, 35, 36, 32));
  });

  testWidgets('is at the left of a bubble laid at the right, and stays in '
      'the chat', (tester) async {
    await show(tester, _spot(onLeft: true));
    expect(control.resting.center, const Offset(4 + 18 - 20, 51));
    control.hide();
    await show(tester, _spot(onLeft: true, bounds: _bounds.inflate(100)));
    expect(control.resting.center, const Offset(-7, 51));
  });

  testWidgets('is at full size within 10 of it, and opens after 25 ms on it', (
    tester,
  ) async {
    await show(tester);
    control.pointerAt(_spot(), const Offset(180, 50));
    expect(control.stage, QuickReactionStage.near);
    await tester.pump(_ms(500));
    expect(control.stage, QuickReactionStage.near);

    control.pointerAt(_spot(), on);
    await tester.pump(_ms(24));
    expect(control.stage, QuickReactionStage.near);
    await tester.pump(_ms(1));
    expect(control.stage, QuickReactionStage.open);
    // Two steps of 28 and 2 at each end more, upwards.
    expect(control.up, isTrue);
    expect(control.grown, const Rect.fromLTRB(189, -25, 225, 67));
  });

  testWidgets('goes 300 ms after the pointer left the message', (tester) async {
    await show(tester);
    control.pointerGone(1);
    await tester.pump(_ms(299));
    expect(control.stage, QuickReactionStage.shown);
    await tester.pump(_ms(1));
    expect(control.stage, QuickReactionStage.hidden);
  });

  testWidgets('stays when the pointer is back in time', (tester) async {
    await show(tester);
    control.pointerGone(1);
    await tester.pump(_ms(200));
    control.pointerAt(_spot(), _inside);
    await tester.pump(_ms(500));
    expect(control.stage, QuickReactionStage.shown);
  });

  testWidgets('leaving the message for the control is not leaving', (
    tester,
  ) async {
    await show(tester);
    control
      ..pointerAt(_spot(), on, onControl: true)
      ..pointerGone(1);
    await tester.pump(_ms(500));
    expect(control.stage, QuickReactionStage.open);
    control.pointerGone(1, onControl: true);
    expect(control.stage, QuickReactionStage.hidden);
  });

  testWidgets('goes at once when the pointer leaves the open list', (
    tester,
  ) async {
    await open(tester);
    control.pointerGone(1);
    expect(control.stage, QuickReactionStage.hidden);
  });

  testWidgets('closes its list, and stays, when the pointer goes back into '
      'the message', (tester) async {
    await open(tester);
    control.pointerAt(_spot(), _inside);
    expect(control.stage, QuickReactionStage.shown);
  });

  testWidgets('goes at once for another message, which waits for its own', (
    tester,
  ) async {
    await show(tester);
    control.pointerAt(_spot(message: 2), _inside);
    expect(control.stage, QuickReactionStage.hidden);
    await tester.pump(_ms(300));
    expect(control.stage, QuickReactionStage.shown);
    expect(control.spot!.message, 2);
    // The first one's late exit is not the second's.
    control.pointerGone(1);
    await tester.pump(_ms(500));
    expect(control.stage, QuickReactionStage.shown);
  });

  testWidgets('does not show where nothing is offered, nor after a pointer '
      'that left', (tester) async {
    await show(tester, _spot(count: 0));
    expect(control.stage, QuickReactionStage.hidden);
    control
      ..pointerAt(_spot(), _inside)
      ..pointerGone(1);
    await tester.pump(_ms(500));
    expect(control.stage, QuickReactionStage.hidden);
  });

  testWidgets('goes when what it offered is gone (a selection)', (
    tester,
  ) async {
    await show(tester);
    control.pointerAt(_spot(count: 0), _inside);
    expect(control.stage, QuickReactionStage.hidden);
  });

  testWidgets('grows down where only that has room', (tester) async {
    final low = _spot(bounds: const Rect.fromLTWH(-20, 0, 600, 800));
    await open(tester, low);
    expect(control.up, isFalse);
    expect(control.grown, const Rect.fromLTRB(189, 35, 225, 127));
  });

  testWidgets('a long list adds 100 and scrolls, two reactions a turn', (
    tester,
  ) async {
    final many = _spot(count: 10);
    await open(tester, many);
    expect(control.grown.height, 132);
    expect(control.maxScroll, 9 * 28 + 4 - 100);
    // Upwards the first reaction is at the bottom.
    expect(control.turn(-500), isTrue);
    expect(control.scroll, 56);
    for (var i = 0; i < 9; i++) {
      control.turn(-500);
    }
    expect(control.scroll, control.maxScroll);
    control.turn(20);
    expect(control.scroll, control.maxScroll - 20);
  });

  testWidgets('leaves the wheel to the chat when it has nothing to scroll', (
    tester,
  ) async {
    await show(tester);
    expect(control.turn(20), isFalse);
    control.pointerAt(_spot(), on);
    await tester.pump(_ms(25));
    expect(control.turn(20), isFalse);
  });

  testWidgets('a burst of presses chooses once, and the control goes', (
    tester,
  ) async {
    await open(tester);
    for (var i = 0; i < 5; i++) {
      control.choose(const Reaction.emoji('1'), Rect.zero);
    }
    expect(chosen, [(1, const Reaction.emoji('1'))]);
    expect(control.stage, QuickReactionStage.hidden);
    await tester.pump(_ms(500));
    expect(control.stage, QuickReactionStage.hidden);
  });

  testWidgets('tells each stage and each scroll once, and nothing after the '
      'dispose', (tester) async {
    final stages = <QuickReactionStage>[];
    final scrolls = <double>[];
    control
      ..addStageListener(stages.add)
      ..addStageListener(stages.add)
      ..addScrollListener(scrolls.add);
    await open(tester, _spot(count: 10));
    control
      ..turn(-10)
      ..turn(500)
      ..turn(500)
      ..hide()
      ..hide();
    expect(stages, const [
      QuickReactionStage.shown,
      QuickReactionStage.near,
      QuickReactionStage.open,
      QuickReactionStage.hidden,
    ]);
    expect(scrolls, const [10.0, 0.0]);

    stages.clear();
    await show(tester);
    stages.clear();
    control
      ..dispose()
      ..hide()
      ..pointerAt(_spot(), on);
    await tester.pump(_ms(500));
    expect(stages, isEmpty);
    expect(control.stage, QuickReactionStage.hidden);
  });

  testWidgets('does not come for a message gone from the chat', (tester) async {
    control
      ..pointerAt(_spot(), _inside)
      ..forget(1);
    await tester.pump(_ms(500));
    expect(control.stage, QuickReactionStage.hidden);
    await show(tester);
    control.forget(2);
    expect(control.stage, QuickReactionStage.shown);
    control.forget(1);
    expect(control.stage, QuickReactionStage.hidden);
  });
}
