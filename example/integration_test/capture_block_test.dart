import 'dart:ffi';
import 'dart:io';

import 'package:chat_scroll_view_example/src/common/platform/secure_window.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/view_once_device_platform.dart';
import 'package:flutter/widgets.dart' hide Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// The app's window out of screenshots and recordings, through the runner's
/// own native code.
///
/// `flutter test integration_test/capture_block_test.dart -d <device-id>`
///
/// Windows is asked back what the window's affinity is; macOS, whose own
/// answer goes stale, takes a picture of this window alone, which needs no
/// leave of the user. With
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
    if (Platform.isMacOS) expect(await _MacPicture.isBlank(), isFalse);
    expect(await chat.set(secure: true), expected);
    expect(await once.set(secure: true), expected);
    expect(await once.set(secure: false), expected);
    await show(tester, 'hidden');
    if (Platform.isMacOS) expect(await _MacPicture.isBlank(), isTrue);
    if (before != null) expect(_WindowsAffinity.read(), isNot(before));

    expect(await chat.set(secure: false), expected);
    await show(tester, 'shown again');
    if (Platform.isMacOS) expect(await _MacPicture.isBlank(), isFalse);
    expect(_WindowsAffinity.read(), before);

    // A second time as the first: what it goes back to was read once.
    expect(await once.set(secure: true), expected);
    if (Platform.isMacOS) expect(await _MacPicture.isBlank(), isTrue);
    expect(await once.set(secure: false), expected);
    if (Platform.isMacOS) expect(await _MacPicture.isBlank(), isFalse);
    expect(_WindowsAffinity.read(), before);
  });

  testWidgets(
    'iOS tells of a screenshot and of a recording',
    (tester) async {
      final device = ViewOnceDevice$Platform();
      var heard = 0;
      device.addScreenshotListener(() {
        heard++;
        debugPrint(
          'capture block: told, recorded is ${device.isScreenRecorded}',
        );
      });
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

final class _Rect extends Struct {
  @Double()
  external double x;
  @Double()
  external double y;
  @Double()
  external double width;
  @Double()
  external double height;
}

/// What a capture of the test's own window gets on macOS.
abstract final class _MacPicture {
  /// Whether the middle of the window is missing from it.
  static Future<bool> isBlank() async {
    // The window server's next picture, not the last.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final process = DynamicLibrary.process();
    final classOf = process
        .lookupFunction<
          Pointer<Void> Function(Pointer<Uint8>),
          Pointer<Void> Function(Pointer<Uint8>)
        >('objc_getClass');
    final selector = process
        .lookupFunction<
          Pointer<Void> Function(Pointer<Uint8>),
          Pointer<Void> Function(Pointer<Uint8>)
        >('sel_registerName');
    final send = process
        .lookupFunction<
          Pointer<Void> Function(Pointer<Void>, Pointer<Void>),
          Pointer<Void> Function(Pointer<Void>, Pointer<Void>)
        >('objc_msgSend');
    final numberOf = process
        .lookupFunction<
          IntPtr Function(Pointer<Void>, Pointer<Void>),
          int Function(Pointer<Void>, Pointer<Void>)
        >('objc_msgSend');
    final app = send(
      _named('NSApplication', classOf),
      _named('sharedApplication', selector),
    );
    final windows = send(app, _named('windows', selector));
    final window = send(windows, _named('firstObject', selector));
    expect(window, isNot(nullptr), reason: 'the test has a window');

    final rect = calloc(sizeOf<_Rect>()).cast<_Rect>();
    // The null rectangle: as large as the window.
    rect.ref
      ..x = double.infinity
      ..y = double.infinity;
    const thisWindowOnly = 1 << 3;
    const withoutShadow = 1 << 0;
    final image =
        process.lookupFunction<
          Pointer<Void> Function(_Rect, Uint32, Uint32, Uint32),
          Pointer<Void> Function(_Rect, int, int, int)
        >('CGWindowListCreateImage')(
          rect.ref,
          thisWindowOnly,
          numberOf(window, _named('windowNumber', selector)),
          withoutShadow,
        );
    free(rect.cast());
    if (image == nullptr) return true;

    int sizeOfImage(String function) =>
        process.lookupFunction<
          Size Function(Pointer<Void>),
          int Function(Pointer<Void>)
        >(function)(image);
    Pointer<Void> partOf(String function, Pointer<Void> whole) =>
        process.lookupFunction<
          Pointer<Void> Function(Pointer<Void>),
          Pointer<Void> Function(Pointer<Void>)
        >(function)(whole);
    final data = partOf(
      'CGDataProviderCopyData',
      partOf('CGImageGetDataProvider', image),
    );
    final bytes = partOf('CFDataGetBytePtr', data).cast<Uint8>();
    final middle =
        sizeOfImage('CGImageGetHeight') ~/
            4 *
            sizeOfImage('CGImageGetBytesPerRow') +
        sizeOfImage('CGImageGetWidth') ~/ 2 * 4;
    final pixel = [for (var i = 0; i < 4; i++) bytes[middle + i]];
    debugPrint('capture block: the middle of the picture is $pixel');
    final release = process
        .lookupFunction<
          Void Function(Pointer<Void>),
          void Function(Pointer<Void>)
        >('CFRelease');
    release(data);
    release(image);
    return pixel.every((channel) => channel == 0);
  }

  static Pointer<Uint8> calloc(int bytes) =>
      DynamicLibrary.process().lookupFunction<
        Pointer<Uint8> Function(Size, Size),
        Pointer<Uint8> Function(int, int)
      >('calloc')(1, bytes);

  static void free(Pointer<Uint8> memory) =>
      DynamicLibrary.process().lookupFunction<
        Void Function(Pointer<Uint8>),
        void Function(Pointer<Uint8>)
      >('free')(memory);

  static Pointer<Void> _named(
    String name,
    Pointer<Void> Function(Pointer<Uint8>) find,
  ) {
    final memory = calloc(name.length + 1);
    for (final (index, unit) in name.codeUnits.indexed) {
      memory[index] = unit;
    }
    final found = find(memory);
    free(memory);
    return found;
  }
}
