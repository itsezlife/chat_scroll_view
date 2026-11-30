/// The height the panel opens at when no keyboard height is known, by
/// platform, device class and orientation: on iOS the standard keyboard
/// height of the device (keyboard plus suggestion bar, home-indicator band
/// included), elsewhere a height by window class that a turned phone keeps.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_presentation/panel_presentation.dart';
import 'package:panel_presentation/testing.dart';

const _slide = MotionSpec(Duration(milliseconds: 200), Curves.linear);

/// One device class: its portrait window, the bottom safe area it reports
/// in each orientation, and the panel's full height (safe area included)
/// expected in each.
typedef _Device = ({
  String name,
  double width,
  double height,
  double portraitSafe,
  double landscapeSafe,
  double portrait,
  double landscape,
});

const List<_Device> _iOS = [
  (
    name: 'a 440 x 956 phone',
    width: 440,
    height: 956,
    portraitSafe: 34,
    landscapeSafe: 21,
    portrait: 345,
    landscape: 209,
  ),
  (
    name: 'a 430 x 932 phone',
    width: 430,
    height: 932,
    portraitSafe: 34,
    landscapeSafe: 21,
    portrait: 345,
    landscape: 209,
  ),
  (
    name: 'a 428 x 926 phone',
    width: 428,
    height: 926,
    portraitSafe: 34,
    landscapeSafe: 21,
    portrait: 345,
    landscape: 209,
  ),
  (
    name: 'a 414 x 896 phone',
    width: 414,
    height: 896,
    portraitSafe: 34,
    landscapeSafe: 21,
    portrait: 345,
    landscape: 209,
  ),
  (
    name: 'a 420 x 912 phone',
    width: 420,
    height: 912,
    portraitSafe: 34,
    landscapeSafe: 21,
    portrait: 335,
    landscape: 209,
  ),
  (
    name: 'a 402 x 874 phone',
    width: 402,
    height: 874,
    portraitSafe: 34,
    landscapeSafe: 21,
    portrait: 335,
    landscape: 209,
  ),
  (
    name: 'a 393 x 852 phone',
    width: 393,
    height: 852,
    portraitSafe: 34,
    landscapeSafe: 21,
    portrait: 335,
    landscape: 209,
  ),
  (
    name: 'a 390 x 844 phone',
    width: 390,
    height: 844,
    portraitSafe: 34,
    landscapeSafe: 21,
    portrait: 335,
    landscape: 209,
  ),
  (
    name: 'a 375 x 812 phone',
    width: 375,
    height: 812,
    portraitSafe: 34,
    landscapeSafe: 21,
    portrait: 335,
    landscape: 209,
  ),
  (
    name: 'a 360 x 780 phone',
    width: 360,
    height: 780,
    portraitSafe: 34,
    landscapeSafe: 21,
    portrait: 335,
    landscape: 209,
  ),
  (
    name: 'a 414 x 736 phone with a home button',
    width: 414,
    height: 736,
    portraitSafe: 0,
    landscapeSafe: 0,
    portrait: 270,
    landscape: 200,
  ),
  (
    name: 'a 375 x 667 phone with a home button',
    width: 375,
    height: 667,
    portraitSafe: 0,
    landscapeSafe: 0,
    portrait: 259,
    landscape: 200,
  ),
  (
    name: 'a 320 x 568 phone with a home button',
    width: 320,
    height: 568,
    portraitSafe: 0,
    landscapeSafe: 0,
    portrait: 252,
    landscape: 199,
  ),
  (
    name: 'a 768 x 1024 tablet',
    width: 768,
    height: 1024,
    portraitSafe: 0,
    landscapeSafe: 0,
    portrait: 312,
    landscape: 398,
  ),
  (
    name: 'a 834 x 1194 tablet',
    width: 834,
    height: 1194,
    portraitSafe: 20,
    landscapeSafe: 20,
    portrait: 332,
    landscape: 418,
  ),
  (
    name: 'a 1024 x 1366 tablet with a home indicator',
    width: 1024,
    height: 1366,
    portraitSafe: 20,
    landscapeSafe: 20,
    portrait: 397,
    landscape: 491,
  ),
  (
    name: 'a 1024 x 1366 tablet with a home button',
    width: 1024,
    height: 1366,
    portraitSafe: 0,
    landscapeSafe: 0,
    portrait: 377,
    landscape: 471,
  ),
  (
    name: 'a 744 x 1133 tablet with a home button',
    width: 744,
    height: 1133,
    portraitSafe: 0,
    landscapeSafe: 0,
    portrait: 377,
    landscape: 418,
  ),
  (
    name: 'a window of no known device',
    width: 400,
    height: 900,
    portraitSafe: 34,
    landscapeSafe: 21,
    portrait: 259,
    landscape: 253,
  ),
];

/// Every family but iOS: the window class of the window's shorter side.
const List<_Device> _byWindowClass = [
  (
    name: 'a 440 x 956 phone',
    width: 440,
    height: 956,
    portraitSafe: 34,
    landscapeSafe: 21,
    portrait: 200 + 34,
    landscape: 200 + 21,
  ),
  (
    name: 'a 360 x 800 phone',
    width: 360,
    height: 800,
    portraitSafe: 24,
    landscapeSafe: 0,
    portrait: 200 + 24,
    landscape: 200,
  ),
  (
    name: 'a 600 x 960 tablet',
    width: 600,
    height: 960,
    portraitSafe: 0,
    landscapeSafe: 0,
    portrait: 260,
    landscape: 260,
  ),
  (
    name: 'a 900 x 1200 tablet',
    width: 900,
    height: 1200,
    portraitSafe: 0,
    landscapeSafe: 0,
    portrait: 320,
    landscape: 320,
  ),
];

void main() {
  group('opened with no keyboard', () {
    late RecordingDiagnostics diagnostics;
    late FakeImeInput ime;
    late ManualPanelClock clock;
    late ValueNotifier<PanelWindow> window;
    late KeyboardSlot slot;

    setUp(() {
      diagnostics = RecordingDiagnostics.install();
      ime = FakeImeInput();
      clock = ManualPanelClock();
    });

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      slot.dispose();
      window.dispose();
      ime.dispose();
    });

    /// Opens a slot of the default tuning over [at], with the keyboard down
    /// and [safe] reported (a hardware keyboard: nothing ever rises), and
    /// returns the occupancy once the panel is at rest.
    Future<double> openWithNoKeyboard(PanelWindow at, double safe) async {
      final heights = await KeyboardHeightStore.open(FakeKeyValueStore());
      window = ValueNotifier(at);
      ime.report(ImeSample(height: 0, safeAreaBottom: safe));
      slot = KeyboardSlot(
        ime: ime,
        heights: heights,
        window: window,
        clock: clock,
      );
      slot.open(_slide);
      clock.advance(const Duration(seconds: 1));
      slot.advance(const Duration(seconds: 1));
      return slot.occupancy.value.bottom;
    }

    void expectFallback(double bottom, double full, double safe) {
      expect(bottom, full);
      final event = diagnostics.whereOp(PanelPresentationOp.slotHeight).single;
      expect(event.fields['source'], 'fallback');
      expect(event.fields['heightPx'], (full - safe).round());
    }

    for (final (platform, devices) in [
      (TargetPlatform.iOS, _iOS),
      (TargetPlatform.android, _byWindowClass),
      (TargetPlatform.macOS, _byWindowClass),
    ]) {
      group(platform.name, () {
        for (final device in devices) {
          test('${device.name} in portrait', () async {
            debugDefaultTargetPlatformOverride = platform;
            final at = PanelWindow(width: device.width, height: device.height);
            final bottom = await openWithNoKeyboard(at, device.portraitSafe);
            expectFallback(bottom, device.portrait, device.portraitSafe);
          });

          test('${device.name} in landscape', () async {
            debugDefaultTargetPlatformOverride = platform;
            final at = PanelWindow(width: device.height, height: device.width);
            final bottom = await openWithNoKeyboard(at, device.landscapeSafe);
            expectFallback(bottom, device.landscape, device.landscapeSafe);
          });
        }
      });
    }
  });

  group('the default per family', () {
    for (final family in PanelOsFamily.values) {
      test(family.name, () {
        expect(
          KeyboardFallbackHeight.forFamily(family),
          family == PanelOsFamily.iOS
              ? const KeyboardFallbackHeight.iOS()
              : const KeyboardFallbackHeight.windowClass(),
        );
      });
    }

    test("a host's choice wins over the platform", () {
      // The test platform is Android; the host asks for the iOS table.
      const tuning = KeyboardReplacementTuning(
        fallbackHeight: KeyboardFallbackHeight.iOS(),
      );
      expect(
        tuning.fallbackHeight.contentHeight(
          const PanelWindow(width: 440, height: 956),
          safeBottom: 34,
        ),
        311,
      );
    });
  });
}
