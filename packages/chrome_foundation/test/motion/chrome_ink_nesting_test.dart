/// Presses nest: only the innermost pressed target answers, and the target
/// around it keeps its feedback, its scale and its highlight report off.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _outerKey = ValueKey<String>('outer');
const _innerKey = ValueKey<String>('inner');

void main() {
  final outerShown = <bool>[];
  final innerShown = <bool>[];
  var outerTaps = 0;
  var innerTaps = 0;

  setUp(() {
    outerShown.clear();
    innerShown.clear();
    outerTaps = 0;
    innerTaps = 0;
  });

  // A 200 x 200 target with a 60 x 60 one in its top left corner.
  Widget host({
    bool innerEnabled = true,
    bool innerYields = false,
    bool withInner = true,
    ChromeInkKind kind = ChromeInkKind.ripple,
    Widget Function(Widget inner)? around,
  }) {
    Widget inner = ChromeInk(
      key: _innerKey,
      kind: kind,
      color: const Color(0xFF000000),
      onTap: innerEnabled && !innerYields ? () => innerTaps++ : null,
      yieldsTap: innerYields,
      onHighlightChanged: innerShown.add,
      child: const SizedBox(width: 60, height: 60),
    );
    if (around != null) inner = around(inner);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: ChromeInk(
          key: _outerKey,
          kind: kind,
          color: const Color(0xFF000000),
          scale: ChromeInkBounce.card,
          onTap: () => outerTaps++,
          onHighlightChanged: outerShown.add,
          child: SizedBox(
            width: 200,
            height: 200,
            child: Align(
              alignment: Alignment.topLeft,
              child: withInner ? inner : null,
            ),
          ),
        ),
      ),
    );
  }

  Offset onInner(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(_outerKey)) + const Offset(30, 30);
  Offset besideInner(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(_outerKey)) + const Offset(150, 150);

  double outerScale(WidgetTester tester) => tester
      .widgetList<Transform>(
        find.descendant(
          of: find.byKey(_outerKey),
          matching: find.byType(Transform),
        ),
      )
      .first
      .transform
      .storage[0];

  testWidgets('a press on the target inside is that target\'s alone', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    final gesture = await tester.startGesture(onInner(tester));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(innerShown, [true]);
    expect(outerShown, isEmpty);
    expect(outerScale(tester), closeTo(1, 1e-9));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(innerTaps, 1);
    expect(outerTaps, 0);
    expect(innerShown, [true, false]);
    expect(outerShown, isEmpty);
  });

  testWidgets('a press beside the target inside is the outer one\'s', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    final gesture = await tester.startGesture(besideInner(tester));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(outerShown, [true]);
    expect(innerShown, isEmpty);
    expect(outerScale(tester), closeTo(0.99, 1e-9));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(outerTaps, 1);
    expect(innerTaps, 0);
  });

  testWidgets('the outer target answers again after a press inside', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    await tester.tapAt(onInner(tester));
    await tester.pumpAndSettle();
    expect(outerShown, isEmpty);
    final gesture = await tester.startGesture(besideInner(tester));
    await tester.pump();
    expect(outerShown, [true]);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(outerTaps, 1);
  });

  testWidgets('a press inside that a scroll takes never shows the outer one', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          children: [
            SizedBox(height: 200, child: host()),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    final gesture = await tester.startGesture(onInner(tester));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -60));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(innerShown, [true, false]);
    expect(outerShown, isEmpty);
    expect(innerTaps + outerTaps, 0);
  });

  testWidgets('a disabled target inside leaves the press to the outer one', (
    tester,
  ) async {
    await tester.pumpWidget(host(innerEnabled: false));
    final gesture = await tester.startGesture(onInner(tester));
    await tester.pump();
    expect(outerShown, [true]);
    expect(innerShown, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(outerTaps, 1);
  });

  testWidgets(
    'a yielding target inside shows the press and the outer one takes the tap',
    (tester) async {
      await tester.pumpWidget(host(innerYields: true));
      final gesture = await tester.startGesture(onInner(tester));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(innerShown, [true]);
      expect(outerShown, isEmpty);
      expect(outerScale(tester), closeTo(1, 1e-9));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(outerTaps, 1);
      expect(outerShown, isEmpty);
    },
  );

  testWidgets('three levels: only the innermost answers', (tester) async {
    final middleShown = <bool>[];
    await tester.pumpWidget(
      host(
        around: (inner) => ChromeInk(
          kind: ChromeInkKind.ripple,
          color: const Color(0xFF000000),
          onTap: () {},
          onHighlightChanged: middleShown.add,
          child: Padding(padding: const EdgeInsets.all(20), child: inner),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_innerKey)),
    );
    await tester.pump();
    expect(innerShown, [true]);
    expect(middleShown, isEmpty);
    expect(outerShown, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(innerTaps, 1);
    expect(outerTaps, 0);
  });

  testWidgets('a second finger inside stops the outer press at once', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    final first = await tester.startGesture(besideInner(tester), pointer: 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(outerShown, [true]);
    final second = await tester.startGesture(onInner(tester), pointer: 2);
    await tester.pump();
    expect(outerShown, [true, false]);
    expect(innerShown, [true]);
    await second.up();
    await first.up();
    await tester.pumpAndSettle();
    expect(outerShown, [true, false]);
    expect(outerScale(tester), closeTo(1, 1e-9));
  });

  testWidgets('a target removed while pressed frees the outer one', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    final gesture = await tester.startGesture(onInner(tester));
    await tester.pump();
    await tester.pumpWidget(host(withInner: false));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final next = await tester.startGesture(besideInner(tester));
    await tester.pump();
    expect(outerShown, [true]);
    await next.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the hover fill of the outer target hides under a press inside', (
    tester,
  ) async {
    Widget pointerHost() => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: ChromeInk(
          key: _outerKey,
          kind: ChromeInkKind.pointer,
          color: const Color(0xFF000000),
          hoverColor: const Color(0x12000000),
          onTap: () {},
          child: SizedBox(
            width: 200,
            height: 200,
            child: Align(
              alignment: Alignment.topLeft,
              child: ChromeInk(
                key: _innerKey,
                kind: ChromeInkKind.pointer,
                color: const Color(0xFF000000),
                onTap: () {},
                child: const SizedBox(width: 60, height: 60),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(pointerHost());
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: onInner(tester));
    await mouse.moveTo(onInner(tester));
    await tester.pump();
    final outerPaint = find
        .descendant(
          of: find.byKey(_outerKey),
          matching: find.byType(CustomPaint),
        )
        .first;
    final fills = paints..something((method, _) => method == #drawPaint);
    expect(outerPaint, fills);
    await mouse.down(onInner(tester));
    await tester.pump();
    expect(outerPaint, isNot(fills));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(outerPaint, fills);
    await mouse.removePointer();
  });
}
