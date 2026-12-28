import 'package:attach_sheet/src/box/confirm_box_lift.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const wait = Duration(milliseconds: 600);
  // What the pointer does after its press, and what comes of it.
  const cases =
      <
        ({
          String name,
          PointerDeviceKind kind,
          bool hasClick,
          Duration held,
          Offset way,
          List<String> told,
        })
      >[
        (
          name: 'a click of the mouse',
          kind: PointerDeviceKind.mouse,
          hasClick: true,
          held: Duration.zero,
          way: Offset.zero,
          told: ['click'],
        ),
        (
          name: 'a click that shakes',
          kind: PointerDeviceKind.mouse,
          hasClick: true,
          held: Duration.zero,
          way: Offset(1, 0),
          told: ['click'],
        ),
        (
          name: 'the mouse moved up',
          kind: PointerDeviceKind.mouse,
          hasClick: true,
          held: Duration.zero,
          way: Offset(0, -30),
          told: ['lift', 'carry', 'drop'],
        ),
        (
          name: 'the mouse held still',
          kind: PointerDeviceKind.mouse,
          hasClick: true,
          held: wait,
          way: Offset.zero,
          told: ['lift', 'drop'],
        ),
        (
          name: 'the mouse on what no click opens',
          kind: PointerDeviceKind.mouse,
          hasClick: false,
          held: Duration.zero,
          way: Offset.zero,
          told: ['lift', 'drop'],
        ),
        (
          name: 'a tap',
          kind: PointerDeviceKind.touch,
          hasClick: true,
          held: Duration.zero,
          way: Offset.zero,
          told: ['click'],
        ),
        (
          name: 'a finger that moves at once',
          kind: PointerDeviceKind.touch,
          hasClick: true,
          held: Duration.zero,
          way: Offset(0, -30),
          told: ['scroll'],
        ),
        (
          name: 'a finger that waits, then moves',
          kind: PointerDeviceKind.touch,
          hasClick: true,
          held: wait,
          way: Offset(0, -30),
          told: ['lift', 'carry', 'drop'],
        ),
      ];

  late List<String> told;

  Future<void> pump(WidgetTester tester, {bool hasClick = true}) async {
    told = [];
    await tester.pumpWidget(
      Center(
        child: GestureDetector(
          onTap: () => told.add('click'),
          onVerticalDragStart: (details) => told.add('scroll'),
          supportedDevices: const {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
          },
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              ConfirmBoxLiftRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    ConfirmBoxLiftRecognizer
                  >(
                    ConfirmBoxLiftRecognizer.new,
                    (recognizer) => recognizer
                      ..slop = 1
                      ..hold = const Duration(milliseconds: 500)
                      ..hasClick = hasClick
                      ..onLift = ((_) => told.add('lift'))
                      ..onCarry = ((_) => told.add('carry'))
                      ..onDrop = (() => told.add('drop'))
                      ..onCancel = (() => told.add('cancel')),
                  ),
            },
            child: const SizedBox.square(dimension: 100),
          ),
        ),
      ),
    );
  }

  for (final (:name, :kind, :hasClick, :held, :way, told: expected) in cases) {
    testWidgets(name, (tester) async {
      await pump(tester, hasClick: hasClick);
      final gesture = await tester.startGesture(
        const Offset(400, 300),
        kind: kind,
      );
      await tester.pump(held);
      if (way != Offset.zero) await gesture.moveBy(way);
      await gesture.up();
      await tester.pump();
      expect(told, expected);
    });
  }

  testWidgets('the secondary button lifts nothing', (tester) async {
    await pump(tester, hasClick: false);
    final gesture = await tester.startGesture(
      const Offset(400, 300),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await gesture.moveBy(const Offset(30, 0));
    await gesture.up();
    expect(told, isEmpty);
  });

  testWidgets('a pointer taken away cancels, and the next press lifts', (
    tester,
  ) async {
    await pump(tester, hasClick: false);
    Future<TestGesture> press() => tester.startGesture(
      const Offset(400, 300),
      kind: PointerDeviceKind.mouse,
    );
    await (await press()).cancel();
    await (await press()).up();
    expect(told, ['lift', 'cancel', 'lift', 'drop']);
  });

  testWidgets('a burst of presses is a drop for each lift', (tester) async {
    await pump(tester, hasClick: false);
    for (var i = 0; i < 5; i++) {
      final gesture = await tester.startGesture(
        const Offset(400, 300),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.up();
    }
    expect(told, [
      for (var i = 0; i < 5; i++) ...['lift', 'drop'],
    ]);
  });
}
