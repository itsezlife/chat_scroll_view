import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _blue = Color(0xFF298ACF);

Widget _host(
  Widget child, {
  ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: ChromeMotionScope(
    speed: speed,
    child: Align(alignment: Alignment.topLeft, child: child),
  ),
);

Finder get _paint => find.descendant(
  of: find.byType(SendActionIndicator),
  matching: find.byType(CustomPaint),
);

Future<void> _pumpAt(
  WidgetTester tester,
  SendActionAnimation animation,
  Duration at, {
  bool group = false,
}) async {
  await tester.pumpWidget(
    _host(
      SendActionIndicator(animation: animation, color: _blue, group: group),
    ),
  );
  // The loop's clock starts on the frame after the one that built it.
  await tester.pump();
  if (at > Duration.zero) await tester.pump(at);
}

void main() {
  test('each mark has its box', () {
    expect(SendActionAnimation.dots.size, const Size(18, 18));
    expect(SendActionAnimation.record.size, const Size(18, 14));
    expect(SendActionAnimation.upload.size, const Size(18, 14));
    expect(SendActionAnimation.round.size, const Size(12, 10));
    expect(SendActionAnimation.eyes.size, const Size(20, 18));
  });

  testWidgets('the indicator lays out at its box', (tester) async {
    for (final animation in SendActionAnimation.values) {
      await _pumpAt(tester, animation, Duration.zero);
      expect(tester.getSize(_paint), animation.size, reason: '$animation');
    }
  });

  group('typing dots', () {
    testWidgets('rest at 1.33, 6 apart, 9.3 down', (tester) async {
      await _pumpAt(tester, SendActionAnimation.dots, Duration.zero);
      expect(
        _paint,
        paints
          ..circle(x: 3, y: 9.3, radius: 1.33)
          ..circle(x: 9, y: 9.3, radius: 1.33)
          ..circle(x: 15, y: 9.3, radius: 1.33),
      );
    });

    testWidgets('sit 0.8 higher in a group', (tester) async {
      await _pumpAt(
        tester,
        SendActionAnimation.dots,
        Duration.zero,
        group: true,
      );
      expect(_paint, paints..circle(x: 3, y: 8.5, radius: 1.33));
    });

    testWidgets('swell one after another, 150 apart, peak at 320', (
      tester,
    ) async {
      await _pumpAt(
        tester,
        SendActionAnimation.dots,
        const Duration(milliseconds: 320),
      );
      // The first at its peak, the second 170 into its swell, the third
      // 20 into it.
      double swell(double ms) => 1.33 + Curves.decelerate.transform(ms / 320);
      expect(
        _paint,
        paints
          ..circle(x: 3, radius: 2.33)
          ..circle(x: 9, radius: swell(170))
          ..circle(x: 15, radius: swell(20)),
      );
    });

    testWidgets('keep their lag cycle after cycle', (tester) async {
      await _pumpAt(
        tester,
        SendActionAnimation.dots,
        const Duration(milliseconds: 800 + 320),
      );
      expect(_paint, paints..circle(x: 3, radius: 2.33));
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        _paint,
        paints
          ..circle(x: 3)
          ..circle(x: 9, radius: 2.33),
      );
    });
  });

  testWidgets('recording arcs widen 4 apart, the first fading in', (
    tester,
  ) async {
    await _pumpAt(
      tester,
      SendActionAnimation.record,
      const Duration(milliseconds: 400),
    );
    // Halfway: the innermost at radius 2, then 6, 10, 14.
    expect(
      _paint,
      paints
        ..arc(
          rect: Rect.fromCircle(center: const Offset(0, 9), radius: 2),
          strokeWidth: 2,
          color: _blue.withValues(alpha: 0.5),
        )
        ..arc(rect: Rect.fromCircle(center: const Offset(0, 9), radius: 6))
        ..arc(rect: Rect.fromCircle(center: const Offset(0, 9), radius: 10))
        ..arc(
          rect: Rect.fromCircle(center: const Offset(0, 9), radius: 14),
          color: _blue.withValues(alpha: 0.5),
        ),
    );
  });

  testWidgets('upload chevrons are one path each, 5 apart', (tester) async {
    await _pumpAt(
      tester,
      SendActionAnimation.upload,
      const Duration(milliseconds: 250),
    );
    expect(
      _paint,
      paints
        ..path(
          // Inside each chevron's bend: from x to x + 4, 4 down to 12.
          includes: const [Offset(3.5, 8)],
          excludes: const [Offset(8.5, 8)],
          strokeWidth: 2,
        )
        ..path(includes: const [Offset(8.5, 8)])
        ..path(includes: const [Offset(13.5, 8)]),
    );
  });

  testWidgets('the round dot fades from 55 up and back over 400 each way', (
    tester,
  ) async {
    await _pumpAt(tester, SendActionAnimation.round, Duration.zero);
    expect(
      _paint,
      paints..circle(
        x: 6,
        y: 9,
        radius: 4,
        color: _blue.withValues(alpha: 55 / 255),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(_paint, paints..circle(color: _blue));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_paint, paints..circle(color: _blue.withValues(alpha: 55 / 255)));
  });

  testWidgets('each sticker eye is one path, the pupil inside its ring', (
    tester,
  ) async {
    await _pumpAt(tester, SendActionAnimation.eyes, Duration.zero);
    // At rest the pupils look to the end (x 4.9 in each 7 wide eye) and the
    // eyes have drifted 1.5 that way.
    expect(
      _paint,
      paints
        ..path(
          includes: const [Offset(0.6 + 1.5 + 4.9, 2.4 + 5.5)],
          excludes: const [Offset(0.6 + 1.5 + 3.5 - 1.5, 2.4 + 5.5)],
        )
        ..path(includes: const [Offset(9.6 + 1.5 + 4.9, 2.4 + 5.5)]),
    );
    // Past the swing the pupils look to the start.
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      _paint,
      paints..path(includes: const [Offset(0.6 + 2.1, 2.4 + 5.5)]),
    );
  });

  testWidgets('the loop stops with the widget and stands still at no motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const SendActionIndicator(
          animation: SendActionAnimation.dots,
          color: _blue,
        ),
        speed: ChromeMotionSpeed.instant,
      ),
    );
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pump(const Duration(milliseconds: 320));
    expect(_paint, paints..circle(x: 3, radius: 1.33));

    await tester.pumpWidget(
      _host(
        const SendActionIndicator(
          animation: SendActionAnimation.dots,
          color: _blue,
        ),
      ),
    );
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(_host(const SizedBox()));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a new mark starts from its rest frame', (tester) async {
    await _pumpAt(
      tester,
      SendActionAnimation.upload,
      const Duration(milliseconds: 320),
    );
    await tester.pumpWidget(
      _host(
        const SendActionIndicator(
          animation: SendActionAnimation.dots,
          color: _blue,
        ),
      ),
    );
    expect(_paint, paints..circle(x: 3, radius: 1.33));
  });
}
