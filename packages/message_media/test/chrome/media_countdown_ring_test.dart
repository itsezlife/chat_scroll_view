/// The ring of an opened photo or video that goes after some seconds.
///
/// | Left | Ring | Sparks |
/// | --- | --- | --- |
/// | all | whole, from the top | off the top |
/// | a part | that part, against the clock from the top | off its end |
/// | nothing | none | none |
/// | a part, no motion | that part | none |
///
/// **Seam:** `MediaCountdownRing` and `MediaCountdownSeconds` with a clock of
/// the test, `MediaCountdownRingFrame` as a function of the share left.
library;

import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

void main() {
  final start = DateTime.utc(2026, 5, 4, 12);
  final countdown = MediaCountdown(
    endsAt: start.add(const Duration(seconds: 10)),
    total: const Duration(seconds: 10),
  );
  late DateTime now;
  DateTime clock() => now;

  setUp(() => now = start);

  group('frame', () {
    const look = MediaCountdownRingLook(inset: 5);
    MediaCountdownRingFrame at(double share) =>
        MediaCountdownRingFrame.at(const Size(48, 48), look, share);

    for (final (share, sweep, end) in [
      (1.0, -2 * math.pi, const Offset(24, 5)),
      (0.75, -1.5 * math.pi, const Offset(43, 24)),
      (0.5, -math.pi, const Offset(24, 43)),
      (0.25, -0.5 * math.pi, const Offset(5, 24)),
      (0.0, 0.0, const Offset(24, 5)),
    ]) {
      test('$share left', () {
        final frame = at(share);
        expect(frame.start, -math.pi / 2);
        expect(frame.sweep, closeTo(sweep, 1e-9));
        expect(frame.circle, const Rect.fromLTRB(5, 5, 43, 43));
        expect((frame.from - end).distance, lessThan(1e-9));
      });
    }
  });

  group('ring', () {
    Future<void> show(
      WidgetTester tester, {
      MediaRunningCountdown? running,
      bool isStill = false,
    }) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ChromeMotionScope(
          speed: isStill ? ChromeMotionSpeed.instant : ChromeMotionSpeed.normal,
          child: Center(
            child: SizedBox.square(
              dimension: 48,
              child: MediaCountdownRing(
                running: running,
                look: const MediaCountdownRingLook(),
              ),
            ),
          ),
        ),
      ),
    );

    RenderObject box(WidgetTester tester) => tester.renderObject(
      find.descendant(
        of: find.byType(MediaCountdownRing),
        matching: find.byType(CustomPaint),
      ),
    );

    testWidgets('it follows the clock on each frame', (tester) async {
      await show(tester, running: (countdown: countdown, now: clock));
      expect(box(tester), paints..arc(sweepAngle: -2 * math.pi));
      now = start.add(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        box(tester),
        paints..arc(startAngle: -math.pi / 2, sweepAngle: -math.pi),
      );
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('it draws nothing once the time is over, and rests', (
      tester,
    ) async {
      await show(tester, running: (countdown: countdown, now: clock));
      now = start.add(const Duration(seconds: 10));
      await tester.pump(const Duration(milliseconds: 16));
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(box(tester), paintsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('sparks fly off its end, none where nothing moves', (
      tester,
    ) async {
      for (final isStill in [false, true]) {
        now = start.add(const Duration(seconds: 2));
        await tester.pumpWidget(const SizedBox());
        await show(
          tester,
          running: (countdown: countdown, now: clock),
          isStill: isStill,
        );
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        final points = paints
          ..arc()
          ..something((method, _) => method == #drawRawPoints);
        expect(box(tester), isStill ? isNot(points) : points);
      }
    });

    testWidgets('without a time it stands whole and costs no frame', (
      tester,
    ) async {
      await show(tester);
      expect(box(tester), paints..arc(sweepAngle: -2 * math.pi));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('the seconds are built once for each, up to nothing', (
    tester,
  ) async {
    final built = <int>[];
    now = start.add(const Duration(milliseconds: 7600));
    await tester.pumpWidget(
      MediaCountdownSeconds(
        running: (countdown: countdown, now: clock),
        builder: (_, seconds) {
          built.add(seconds);
          return const SizedBox();
        },
      ),
    );
    for (var i = 0; i < 40; i++) {
      now = now.add(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(built, [3, 2, 1, 0]);
  });
}
