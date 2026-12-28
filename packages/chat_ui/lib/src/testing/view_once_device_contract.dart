import 'dart:async';

import 'package:chat_ui/src/view_once/view_once_seams.dart';
import 'package:flutter_test/flutter_test.dart';

/// What a [ViewOnceDeviceContract] run needs: the seam and the device behind
/// it.
final class ViewOnceDeviceHarness {
  /// A harness over [device], which holds nothing yet.
  const ViewOnceDeviceHarness({
    required this.device,
    required this.isHidden,
    this.takeScreenshot,
    this.startRecording,
    this.stopRecording,
    this.close,
  });

  /// The seam under test.
  final ViewOnceDevice device;

  /// Whether the app's window is out of captures now; null where the platform
  /// cannot hide it.
  final bool Function()? isHidden;

  /// The user takes a screenshot; null where the platform does not tell.
  final FutureOr<void> Function()? takeScreenshot;

  /// A recording of the screen begins; null where the platform does not tell.
  final FutureOr<void> Function()? startRecording;

  /// The recording ends.
  final FutureOr<void> Function()? stopRecording;

  /// Releases the seam after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [ViewOnceDevice] must have, as a test suite to run
/// against an implementation.
abstract final class ViewOnceDeviceContract {
  /// Runs the [ViewOnceDevice] contract against the harnesses [create]
  /// returns; [create] is called once per test.
  static void run(FutureOr<ViewOnceDeviceHarness> Function() create) {
    group('ViewOnceDevice contract', () {
      late ViewOnceDeviceHarness h;

      setUp(() async => h = await create());
      tearDown(() async => h.close?.call());

      Future<void> expectHidden(Matcher matcher) async {
        await pumpEventQueue();
        if (h.isHidden case final isHidden?) expect(isHidden(), matcher);
      }

      test('hides the window from the guard to its release', () async {
        await expectHidden(isFalse);
        h.device.guard(isHidden: true, staysAwake: false);
        await expectHidden(isTrue);
        h.device.release();
        await expectHidden(isFalse);
      });

      test('a guard that hides nothing leaves the window', () async {
        h.device.guard(isHidden: false, staysAwake: true);
        await expectHidden(isFalse);
        h.device.release();
        await expectHidden(isFalse);
      });

      test('a guard taken anew is one, released once', () async {
        h.device
          ..guard(isHidden: true, staysAwake: false)
          ..guard(isHidden: true, staysAwake: false)
          ..release();
        await expectHidden(isFalse);
      });

      test('a release more, or with no guard, does nothing', () async {
        h.device.release();
        await expectHidden(isFalse);
        h.device
          ..guard(isHidden: true, staysAwake: false)
          ..release()
          ..release();
        await expectHidden(isFalse);
        h.device.guard(isHidden: true, staysAwake: false);
        await expectHidden(isTrue);
      });

      test('tells a listener of each screenshot, until it leaves', () async {
        final takeScreenshot = h.takeScreenshot;
        if (takeScreenshot == null) return;
        var heard = 0;
        void listen() => heard++;
        h.device.addScreenshotListener(listen);
        await takeScreenshot();
        await pumpEventQueue();
        await takeScreenshot();
        await pumpEventQueue();
        expect(heard, 2);
        h.device.removeScreenshotListener(listen);
        await takeScreenshot();
        await pumpEventQueue();
        expect(heard, 2);
      });

      test('a recording that begins is told as a screenshot is, and lasts '
          'until it ends', () async {
        final startRecording = h.startRecording;
        if (startRecording == null) return;
        var heard = 0;
        void listen() => heard++;
        h.device.addScreenshotListener(listen);
        expect(h.device.isScreenRecorded, isFalse);
        await startRecording();
        await pumpEventQueue();
        expect(h.device.isScreenRecorded, isTrue);
        expect(heard, 1);
        await h.stopRecording?.call();
        await pumpEventQueue();
        expect(h.device.isScreenRecorded, isFalse);
        expect(heard, 1);
      });
    });
  }
}
