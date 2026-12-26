import 'dart:ffi';
import 'dart:io';

import 'package:chat_scroll_view_example/src/common/platform/secure_window.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/view_once_device_platform.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// The app's window out of screenshots and recordings, through the runner's
/// own native code.
///
/// `flutter test integration_test/capture_block_test.dart -d <device-id>`
///
/// Windows is asked back what the window's affinity is. With
/// `--dart-define=LOOK=true` each state stays for a few seconds, and iOS waits
/// for a screenshot and a recording: for a person, or a program, that looks
/// from outside.
///
/// **On a phone it takes the installed app's place, and the app's data with
/// it.**
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const looks = bool.fromEnvironment('LOOK');
  final hides = Platform.isAndroid || Platform.isMacOS || Platform.isWindows;

  Future<void> show(WidgetTester tester, String what) async {
    await tester.pumpWidget(
      ColoredBox(
        color: const Color(0xFF00AA44),
        child: Center(child: Text(what, textDirection: TextDirection.ltr)),
      ),
    );
    debugPrint('capture block: $what');
    if (looks) await Future<void>.delayed(const Duration(seconds: 4));
  }

  testWidgets('the window is hidden while one claim is left, and is as it was '
      'after', (tester) async {
    final window = SecureWindow();
    final (chat, once) = (SecureWindowClaim(window), SecureWindowClaim(window));
    final expected = hides
        ? SecureWindowOutcome.applied
        : SecureWindowOutcome.cannot;
    final before = _WindowsAffinity.read();

    await show(tester, 'shown');
    expect(await chat.set(secure: true), expected);
    expect(await once.set(secure: true), expected);
    expect(await once.set(secure: false), expected);
    await show(tester, 'hidden');
    if (before != null) expect(_WindowsAffinity.read(), isNot(before));

    expect(await chat.set(secure: false), expected);
    await show(tester, 'shown again');
    expect(_WindowsAffinity.read(), before);
  });

  testWidgets(
    'iOS tells of a screenshot and of a recording',
    (tester) async {
      final device = ViewOnceDevice$Platform();
      var heard = 0;
      device.addScreenshotListener(() => heard++);
      await show(tester, 'take a screenshot, then record the screen');
      expect(device.isScreenRecorded, isFalse);
      final clock = Stopwatch()..start();
      while (heard < 2 && clock.elapsed < const Duration(minutes: 1)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(heard, 2);
      expect(device.isScreenRecorded, isTrue);
    },
    skip: !(Platform.isIOS && looks),
  );
}

/// What Windows says of the test's own window.
abstract final class _WindowsAffinity {
  /// The affinity, or null on another system.
  static int? read() {
    if (!Platform.isWindows) return null;
    final user = DynamicLibrary.open('user32.dll');
    final kernel = DynamicLibrary.open('kernel32.dll');
    final allocate = kernel
        .lookupFunction<
          Pointer<Uint16> Function(Uint32, IntPtr),
          Pointer<Uint16> Function(int, int)
        >('LocalAlloc');
    final free = kernel
        .lookupFunction<
          Pointer<Void> Function(Pointer<Uint16>),
          Pointer<Void> Function(Pointer<Uint16>)
        >('LocalFree');
    final find = user
        .lookupFunction<
          Pointer<Void> Function(Pointer<Uint16>, Pointer<Void>),
          Pointer<Void> Function(Pointer<Uint16>, Pointer<Void>)
        >('FindWindowW');
    final affinity = user
        .lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<Uint32>),
          int Function(Pointer<Void>, Pointer<Uint32>)
        >('GetWindowDisplayAffinity');

    const name = 'FLUTTER_RUNNER_WIN32_WINDOW';
    // Zeroed (LPTR), so the name ends and the answer starts at none.
    const zeroed = 0x40;
    final memory = allocate(zeroed, 128);
    try {
      for (final (index, unit) in name.codeUnits.indexed) {
        memory[index] = unit;
      }
      final window = find(memory, nullptr);
      expect(window, isNot(nullptr), reason: 'the test has a window');
      final answer = (memory + 60).cast<Uint32>();
      expect(affinity(window, answer), isNot(0));
      return answer.value;
    } finally {
      free(memory);
    }
  }
}
