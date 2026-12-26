/// The app's window out of captures: what each platform is asked, and that it
/// is as before only once nobody wants it hidden any more.
///
/// **Seam:** `SecureWindow` over the platform's side of its channel.
library;

import 'package:chat_scroll_view_example/src/common/platform/secure_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('secure_window_test');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<Object?> asked;
  late SecureWindow window;

  void onPlatform(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  void answer(Future<Object?> Function() platform) =>
      messenger.setMockMethodCallHandler(channel, (call) {
        expect(call.method, 'secureWindow');
        asked.add(call.arguments);
        return platform();
      });

  setUp(() {
    asked = [];
    window = SecureWindow(channel: channel);
    answer(() async => true);
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.macOS,
    TargetPlatform.windows,
  ]) {
    test('${platform.name} hides the window and shows it again', () async {
      onPlatform(platform);
      final claim = SecureWindowClaim(window);
      expect(await claim.set(secure: true), SecureWindowOutcome.applied);
      expect(asked, [true]);
      expect(await claim.set(secure: false), SecureWindowOutcome.applied);
      expect(asked, [true, false]);
    });
  }

  test('it stays hidden until the last claim is over', () async {
    onPlatform(TargetPlatform.android);
    final chat = SecureWindowClaim(window);
    final once = SecureWindowClaim(window);
    await chat.set(secure: true);
    expect(await once.set(secure: true), SecureWindowOutcome.applied);
    expect(await once.set(secure: false), SecureWindowOutcome.applied);
    expect(asked, [true]);
    await chat.set(secure: false);
    expect(asked, [true, false]);
  });

  test('a claim said twice is one, and one let go twice takes no other '
      'with it', () async {
    onPlatform(TargetPlatform.android);
    final chat = SecureWindowClaim(window);
    final once = SecureWindowClaim(window);
    await chat.set(secure: true);
    await once.set(secure: true);
    await once.set(secure: true);
    await once.set(secure: false);
    await once.set(secure: false);
    expect(asked, [true]);
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.linux]) {
    test('${platform.name} cannot, and is not asked', () async {
      onPlatform(platform);
      expect(
        await SecureWindowClaim(window).set(secure: true),
        SecureWindowOutcome.cannot,
      );
      expect(asked, isEmpty);
    });
  }

  for (final (why, platform) in <(String, Future<Object?> Function())>[
    ('the window stayed as it was', () async => false),
    ('the platform threw', () async => throw PlatformException(code: 'x')),
    ('there is no platform side', () => throw MissingPluginException()),
  ]) {
    test('it says so when $why', () async {
      onPlatform(TargetPlatform.windows);
      answer(platform);
      expect(
        await SecureWindowClaim(window).set(secure: true),
        SecureWindowOutcome.failed,
      );
    });
  }
}
