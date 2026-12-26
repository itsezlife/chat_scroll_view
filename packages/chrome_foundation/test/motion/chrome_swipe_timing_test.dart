/// The timing of a list row swiped aside: its way back or out, and what
/// plays under it; the threshold's feel per platform.
///
/// **Seam:** `ChromeSwipeTiming`, `ChromeMoment.swipeArmed`.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('back 200 ms and out 120 ms, slow at both ends', () {
    expect(
      ChromeSwipeTiming.springBack,
      const MotionSpec(
        Duration(milliseconds: 200),
        AccelerateDecelerateCurve.instance,
      ),
    );
    expect(
      ChromeSwipeTiming.flyOut,
      const MotionSpec(
        Duration(milliseconds: 120),
        AccelerateDecelerateCurve.instance,
      ),
    );
  });

  test('the reveal 300 ms accelerating, the bounce 170, the corners 150', () {
    expect(
      ChromeSwipeTiming.reveal.duration,
      const Duration(milliseconds: 300),
    );
    expect(ChromeSwipeTiming.reveal.curve.transform(0.5), 0.25);
    expect(
      ChromeSwipeTiming.bounce.duration,
      const Duration(milliseconds: 170),
    );
    expect(
      ChromeSwipeTiming.corners,
      const MotionSpec(Duration(milliseconds: 150), Curves.linear),
    );
    expect(ChromeSwipeTiming.flyOutHold, const Duration(milliseconds: 500));
  });

  testWidgets('the threshold is felt on phones, not on desktop', (
    tester,
  ) async {
    final calls = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      ChromeCues.play(ChromeMoment.swipeArmed);
    }
    debugDefaultTargetPlatformOverride = null;
    expect(calls, [
      for (final platform in TargetPlatform.values)
        if (platform == TargetPlatform.android ||
            platform == TargetPlatform.fuchsia ||
            platform == TargetPlatform.iOS)
          'HapticFeedbackType.mediumImpact',
    ]);
  });
}
