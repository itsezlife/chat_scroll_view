/// The device's sound ports: what the system's own controls say of the app.
///
/// **Seam:** `SoundPorts.device` on a platform a test names.
library;

import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sound_ports.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("Android's entry has its channel and its buttons in the user's "
      'language', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final surface = SoundPorts.device(recordsSilence: true).systemControls!(
      lookupAppLocalizations(const Locale('ru')),
    );
    addTearDown(() => surface?.dispose());

    final AndroidNowPlayingWords(
      :channel,
      :play,
      :pause,
      :stop,
      :previous,
      :next,
      :back,
      :forward,
      :shuffle,
      :repeat,
    ) = (surface! as AndroidNowPlayingSurface).look.words;
    final words = [
      channel, play, pause, stop, previous, next, back, forward, shuffle, //
      repeat,
    ];
    expect(words, everyElement(matches(RegExp(r'^[А-Яа-яё ]+$'))));
    expect(words.toSet(), hasLength(words.length));
  });

  test('an item played once hides the window by the device', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const channel = MethodChannel('chat_scroll_view_example/system');
    final asked = <Object?>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(channel, (call) async {
            asked.add(call.arguments);
            return true;
          });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    SoundPorts.device(recordsSilence: true).viewOnceDevice
      ..guard(isHidden: true, staysAwake: true)
      ..release();
    await pumpEventQueue();
    expect(asked, [true, false]);
  });
}
