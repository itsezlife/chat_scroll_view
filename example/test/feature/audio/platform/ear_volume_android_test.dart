/// Which volume the keys of an Android phone change, as its activity is told.
///
/// **Seam:** the method channel of `EarVolume$Android`.
library;

import 'package:chat_scroll_view_example/src/feature/audio/platform/ear_volume_android.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test('the activity is told as the phone comes to the ear and leaves it', () {
    const channel = MethodChannel('chat_scroll_view_example/system');
    final told = <(String, Object?)>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) {
      told.add((call.method, call.arguments));
      return null;
    });
    addTearDown(
      () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    EarVolume$Android.set(true);
    EarVolume$Android.set(false);

    expect(told, [('volumeKeysAtEar', true), ('volumeKeysAtEar', false)]);
  });
}
