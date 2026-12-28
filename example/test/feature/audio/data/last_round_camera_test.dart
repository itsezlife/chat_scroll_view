/// The camera the next round video starts with, over a restart.
///
/// **Seam:** `LastRoundCamera` over a key-value store.
library;

import 'package:chat_scroll_view_example/src/feature/audio/data/last_round_camera.dart';
import 'package:content_model/content_model.dart' show StoredValue;
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_capture/mpx_capture.dart' show CameraFacing;

void main() {
  test(
    'none is kept at first, then the last one, at the next launch too',
    () async {
      final storage = FakeKeyValueStore();
      final camera = LastRoundCamera(storage);
      expect(await camera.read(), isNull);
      await camera.write(CameraFacing.back);
      expect(await camera.read(), CameraFacing.back);
      expect(await LastRoundCamera(storage).read(), CameraFacing.back);
      await LastRoundCamera(storage).write(CameraFacing.front);
      expect(await LastRoundCamera(storage).read(), CameraFacing.front);
    },
  );

  test('a record that is not understood is none', () async {
    final storage = FakeKeyValueStore();
    await storage.write(
      'round_video',
      'last_camera',
      const StoredValue('sideways', version: 1),
    );
    expect(await LastRoundCamera(storage).read(), isNull);
  });
}
