/// The device while an item played once is open, on each platform: hidden
/// from captures where the window can be, told of them on iOS.
///
/// **Seam:** `ViewOnceDevice$Platform`, held to `ViewOnceDeviceContract`,
/// over the platform's side of its channels.
library;

import 'package:chat_scroll_view_example/src/common/platform/secure_window.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/view_once_device_platform.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_protection.dart'
    show ChatProtectionOp;
import 'package:chat_ui/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const system = MethodChannel('view_once_device_test/system');
  const screen = MethodChannel('view_once_device_test/screen');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late bool isHidden;
  late bool isRecorded;
  late int watched;
  late SecureWindow window;

  setUp(() {
    isHidden = false;
    isRecorded = false;
    watched = 0;
    window = SecureWindow(channel: system);
    messenger
      ..setMockMethodCallHandler(system, (call) async {
        isHidden = call.arguments as bool;
        return true;
      })
      ..setMockMethodCallHandler(screen, (call) async {
        expect(call.method, 'watch');
        watched++;
        return isRecorded;
      });
  });
  tearDown(() {
    messenger
      ..setMockMethodCallHandler(system, null)
      ..setMockMethodCallHandler(screen, null);
    debugDefaultTargetPlatformOverride = null;
  });

  // What the platform's side says by itself.
  Future<void> say(String method, [Object? arguments]) =>
      messenger.handlePlatformMessage(
        screen.name,
        screen.codec.encodeMethodCall(MethodCall(method, arguments)),
        (_) {},
      );

  ViewOnceDevice$Platform deviceOn(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    return ViewOnceDevice$Platform(window: window, screen: screen);
  }

  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.macOS,
    TargetPlatform.windows,
  ]) {
    group('${platform.name}:', () {
      ViewOnceDeviceContract.run(
        () => ViewOnceDeviceHarness(
          device: deviceOn(platform),
          isHidden: () => isHidden,
        ),
      );
    });
  }

  group('iOS:', () {
    ViewOnceDeviceContract.run(
      () => ViewOnceDeviceHarness(
        device: deviceOn(TargetPlatform.iOS),
        isHidden: null,
        takeScreenshot: () => say('screenshot'),
        startRecording: () => say('recorded', true),
        stopRecording: () => say('recorded', false),
      ),
    );

    test(
      'a recording that ran before the app is known, and told to nobody',
      () async {
        isRecorded = true;
        final device = deviceOn(TargetPlatform.iOS);
        var heard = 0;
        device.addScreenshotListener(() => heard++);
        await pumpEventQueue();
        expect(device.isScreenRecorded, isTrue);
        expect(heard, 0);
      },
    );
  });

  test('only iOS is asked to tell of captures', () async {
    for (final platform in TargetPlatform.values) {
      deviceOn(platform);
      await pumpEventQueue();
      expect(
        watched,
        platform == TargetPlatform.iOS ? 1 : 0,
        reason: '$platform',
      );
      watched = 0;
    }
  });

  for (final (platform, works, level, outcome) in [
    (TargetPlatform.android, true, ChatEventLevel.info, 'applied'),
    (TargetPlatform.windows, false, ChatEventLevel.warning, 'failed'),
    (TargetPlatform.linux, true, ChatEventLevel.info, 'cannot'),
  ]) {
    test('the log says what became of it: $outcome', () async {
      final diagnostics = RecordingDiagnostics.install();
      messenger.setMockMethodCallHandler(system, (_) async => works);
      final device = deviceOn(platform)
        ..guard(isHidden: true, staysAwake: false);
      await pumpEventQueue();
      device
        ..release()
        ..release();
      await pumpEventQueue();
      final events = diagnostics.whereOp(ChatProtectionOp.captureBlocked);
      expect(
        [
          for (final event in events) [event.level, event.fields],
        ],
        [
          [
            level,
            {'on': true, 'outcome': outcome},
          ],
          [
            level,
            {'on': false, 'outcome': outcome},
          ],
        ],
      );
    });
  }
}
