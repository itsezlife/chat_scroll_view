import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The test font draws every glyph a square of the font size: one digit
  // is 13 wide, the pill 13 + 2 × 6.333.
  const style = TextStyle(fontSize: 13, color: Color(0xFFFFFFFF));
  const one = 13 + 2 * 6.333;
  const two = 26 + 2 * 6.333;

  Widget host(
    int count, {
    Object? subject,
    ChromeCounterMotion motion = ChromeCounterMotion.dialogRow,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    bool dot = false,
  }) => Directionality(
    textDirection: TextDirection.ltr,
    child: ChromeMotionScope(
      speed: speed,
      child: Align(
        alignment: Alignment.topLeft,
        child: ChromeCounterBadge(
          count: count,
          dot: dot,
          fill: const Color(0xFF229AF0),
          textStyle: style,
          motion: motion,
          subject: subject,
        ),
      ),
    ),
  );

  Size sizeOf(WidgetTester tester) =>
      tester.getSize(find.byType(ChromeCounterBadge));

  testWidgets('the first build shows its count at once', (tester) async {
    await tester.pumpWidget(host(3));
    expect(sizeOf(tester).width, closeTo(one, 1e-6));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a count is written as the format says', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: ChromeCounterBadge(
            count: 1250,
            format: (count) => '1K',
            fill: const Color(0xFF229AF0),
            textStyle: style,
          ),
        ),
      ),
    );
    expect(sizeOf(tester).width, closeTo(two, 1e-6));
  });

  testWidgets('no count takes no room', (tester) async {
    await tester.pumpWidget(host(0));
    expect(sizeOf(tester), Size.zero);
  });

  testWidgets('a dot is a one-digit pill', (tester) async {
    await tester.pumpWidget(host(0, dot: true));
    expect(sizeOf(tester).width, closeTo(8 + 2 * 6.333, 1e-6));
  });

  testWidgets('a change after the quiet rolls, and its box is the new '
      "count's at once", (tester) async {
    await tester.pumpWidget(host(9));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(host(10));
    expect(sizeOf(tester).width, closeTo(two, 1e-6));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 429));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a change within 100 ms of the build shows at once (a row '
      'built for another chat filling in)', (tester) async {
    await tester.pumpWidget(host(3));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(host(4));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a new subject shows its count at once', (tester) async {
    await tester.pumpWidget(host(3, subject: 'a'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(host(12, subject: 'b'));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(sizeOf(tester).width, closeTo(two, 1e-6));
  });

  testWidgets('a count going keeps its room until it has scaled out', (
    tester,
  ) async {
    await tester.pumpWidget(host(12));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(host(0));
    expect(sizeOf(tester).width, closeTo(two, 1e-6));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(sizeOf(tester).width, closeTo(two, 1e-6));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump();
    expect(sizeOf(tester), Size.zero);
  });

  testWidgets('a change mid-roll rolls on from the count it was going to', (
    tester,
  ) async {
    await tester.pumpWidget(host(1));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(host(2));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(host(30));
    expect(sizeOf(tester).width, closeTo(two, 1e-6));
    await tester.pumpAndSettle();
    expect(sizeOf(tester).width, closeTo(two, 1e-6));
  });

  testWidgets('instant motion shows every change at once', (tester) async {
    await tester.pumpWidget(host(1, speed: ChromeMotionSpeed.instant));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(host(0, speed: ChromeMotionSpeed.instant));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(sizeOf(tester), Size.zero);
  });

  testWidgets('the side control preset scales in a count it is built with', (
    tester,
  ) async {
    await tester.pumpWidget(host(3, motion: ChromeCounterMotion.sideControl));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    expect(sizeOf(tester).width, closeTo(one, 1e-6));
  });

  testWidgets('a burst of changes settles on the last count', (tester) async {
    await tester.pumpWidget(host(1));
    await tester.pump(const Duration(milliseconds: 200));
    for (var n = 2; n <= 12; n++) {
      await tester.pumpWidget(host(n));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(sizeOf(tester).width, closeTo(two, 1e-6));
  });
}
