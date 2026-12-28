/// The chat's moving content as the media editor asks for it: any moment, one
/// after another, on renderers that end with the last picture.
///
/// **Seam:** [MovingContent] over a scripted fetcher, the engine's own image
/// codecs on the app's files, and fake animation and video engines.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/feature/media_editor/data/moving_content.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart' show ContentKey;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_lottie/mpx_lottie.dart';
import 'package:mpx_lottie/testing.dart';
import 'package:mpx_video_decoder/mpx_video_decoder.dart';
import 'package:mpx_video_decoder/testing.dart';

final class _Files implements ContentFetcher {
  final Map<MediaKey, String> paths = {};
  int lent = 0;

  @override
  Future<FetchedContent> fetch(FetchRequest request) async {
    final path = paths[request.descriptor.key];
    if (path == null) throw const FetchFailure.permanent('gone');
    lent++;
    return FetchedContent.file(path, onRelease: () => lent--);
  }

  @override
  bool needsDownload(MediaKey key) => false;
}

final class _Lottie implements LottieEngine {
  final FakePixelLottieEngine inner = FakePixelLottieEngine();
  bool isClosed = false;

  @override
  Future<LottieLoadResult> load(Uint8List bytes) => inner.load(bytes);

  @override
  Future<List<LottiePixels?>> renderPixels(List<LottiePixelJob> jobs) =>
      inner.renderPixels(jobs);

  @override
  Future<void> dispose(LottieHandle handle) => inner.dispose(handle);

  @override
  Future<void> close() {
    isClosed = true;
    return inner.close();
  }
}

void main() {
  late _Files files;
  late _Lottie lottie;
  late FakeVideoEngine video;
  late int started;
  late MovingContent content;

  MovingContent over({bool hasEngines = true}) {
    Future<T> start<T>(T engine) async {
      started++;
      return hasEngines ? engine : throw UnsupportedError('No engine');
    }

    return MovingContent(
      MovingContentSource(
        fetcher: files,
        startLottie: () => start(lottie),
        startVideo: () => start(video),
      ),
    );
  }

  setUp(() {
    files = _Files();
    lottie = _Lottie();
    video = FakeVideoEngine();
    started = 0;
    content = over();
  });

  MediaDescriptor media(String path, MediaKind kind) {
    final key = ContentKey.document(path).mediaKey;
    files.paths[key] = path;
    return MediaDescriptor(key: key, kind: kind, animated: true);
  }

  // The app's own files, read by engines that are scripted for them.
  MediaDescriptor star({int frames = 60, int width = 512, int height = 512}) {
    const path = 'assets/lottie_stickers/star.json';
    lottie.inner.accept(
      File(path).readAsBytesSync(),
      LottieInfo(
        width: width,
        height: height,
        frameCount: frames,
        frameRate: 30,
        features: LottieFeatures.none,
      ),
    );
    return media(path, MediaKind.vectorAnimation);
  }

  MediaDescriptor orbit({
    int frames = 20,
    Duration? duration = const Duration(seconds: 1),
  }) {
    const path = 'assets/video_stickers/orbit.webm';
    video.accept(
      File(path).readAsBytesSync(),
      VideoInfo(
        width: 200,
        height: 100,
        duration: duration,
        frameRate: 20,
        hasAlpha: true,
      ),
      frameCount: frames,
    );
    return media(path, MediaKind.video);
  }

  Future<Uint8List> shot(HostPicture$Animated picture, int ms, int side) async {
    final image = await picture.frameAt(Duration(milliseconds: ms), side);
    expect(image.width, image.height, reason: 'it stands in a square');
    expect(image.width, lessThanOrEqualTo(side));
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  Future<HostPicture$Animated> open(MediaDescriptor descriptor) async =>
      (await content.open(descriptor))! as HostPicture$Animated;

  for (final (name, frames, ms) in [
    ('counter_10fps.gif', 10, 100),
    ('counter_25fps.webp', 25, 40),
  ]) {
    test('$name: every frame at its time, again after the end, and an earlier '
        'one', () async {
      final picture = await open(
        media('assets/frame_counter/$name', MediaKind.animatedImage),
      );
      expect(picture.frameRate, closeTo(1000 / ms, 0.01));
      expect(picture.duration.inMilliseconds % ms, 0);
      expect(picture.duration.inMilliseconds, greaterThan(frames * ms ~/ 2));
      final count = picture.duration.inMilliseconds ~/ ms;

      final first = [
        for (var i = 0; i < count; i++) await shot(picture, i * ms, 128),
      ];
      for (var i = 1; i < count; i++) {
        expect(listEquals(first[i], first[i - 1]), isFalse, reason: 'at $i');
      }
      expect(await shot(picture, 0, 128), first[0]);
      expect(await shot(picture, 5 * ms + ms ~/ 2, 128), first[5]);
      expect(await shot(picture, 5 * ms, 128), first[5]);
      expect(await shot(picture, 2 * ms, 128), first[2]);
      expect(await shot(picture, 2 * ms, 64), hasLength(64 * 64 * 4));
      // It has no more than its own pixels.
      expect(await shot(picture, 2 * ms, 512), hasLength(192 * 192 * 4));
      picture.dispose();
      expect(files.lent, 0);
    });
  }

  test('a video sticker: every frame at its time, over and over, in the '
      'middle of a square', () async {
    final picture = await open(orbit());
    expect(picture.duration, const Duration(seconds: 1));
    expect(picture.frameRate, 20);
    int blueOf(Uint8List rgba) => rgba[(50 * 100 + 50) * 4 + 2];
    for (var loop = 0; loop < 2; loop++) {
      for (var i = 0; i < 10; i++) {
        final rgba = await shot(picture, i * 50, 100);
        expect(blueOf(rgba), closeTo(i * 16, 1), reason: 'loop $loop, at $i');
        expect(rgba[(5 * 100 + 50) * 4 + 3], 0, reason: 'above it');
      }
    }
    expect(video.openClips, 1);
    picture.dispose();
    await pumpEventQueue();
    expect(video.openClips, 0);
  });

  test('a video that does not say how long it is is read once', () async {
    final picture = await open(orbit(duration: null));
    expect(picture.duration, const Duration(seconds: 1));
  });

  test('a vector animation is drawn at the side asked for, no larger than '
      'its renderer draws', () async {
    final picture = await open(star(width: 100, height: 50));
    expect(picture.duration, const Duration(seconds: 2));
    expect(await shot(picture, 0, 200), hasLength(200 * 200 * 4));
    final late = await picture.frameAt(const Duration(seconds: 1), 2000);
    expect((late.width, late.height), (512, 512));
    final rgba = (await late.toByteData())!;
    late.dispose();
    expect(rgba.getUint8((256 * 512 + 256) * 4 + 2), 30);
  });

  test('what stands still, has one frame, cannot be read or is gone has no '
      'moving picture', () async {
    final still = media('assets/static_stickers/sun.png', MediaKind.still);
    expect(await content.open(still), isNull);
    expect(files.lent, 0);
    expect(
      await content.open(
        media('assets/static_stickers/sun.png', MediaKind.animatedImage),
      ),
      isNull,
    );
    expect(await content.open(star(frames: 1)), isNull);
    expect(lottie.inner.liveHandles, 0);
    expect(
      await content.open(
        media('assets/video_stickers/pulse.webm', MediaKind.video),
      ),
      isNull,
    );
    expect(
      await content.open(
        MediaDescriptor(
          key: const ContentKey.document('gone').mediaKey,
          kind: MediaKind.animatedImage,
        ),
      ),
      isNull,
    );
    expect(files.lent, 0);
  });

  test('without engines the rest still moves', () async {
    content = over(hasEngines: false);
    expect(await content.open(star()), isNull);
    expect(await content.open(orbit()), isNull);
    expect(await content.open(orbit()), isNull);
    expect(started, 2, reason: 'one try of each');
    final gif = await open(
      media('assets/frame_counter/counter_10fps.gif', MediaKind.animatedImage),
    );
    gif.dispose();
  });

  group('the renderers', () {
    test('start once, and end after the last picture and the editor', () async {
      final a = await open(star());
      final b = await open(star());
      expect(started, 1);
      a.dispose();
      content.dispose();
      await pumpEventQueue();
      expect(lottie.isClosed, isFalse);

      // An export under way after the editor is gone.
      expect(await shot(b, 100, 64), isNotEmpty);
      b.dispose();
      await pumpEventQueue();
      expect(lottie.isClosed, isTrue);
    });

    test('of a picture that opens as the editor closes end too', () async {
      final opening = content.open(star());
      content.dispose();
      final late = await opening;
      expect(lottie.isClosed, isFalse);
      late!.dispose();
      await pumpEventQueue();
      expect(lottie.isClosed, isTrue);
      expect(await content.open(star()), isNull);
    });

    test('are not started for nothing', () async {
      content.dispose();
      await pumpEventQueue();
      expect(started, 0);
    });
  });

  test('frames of images are the host\'s to give away', () async {
    final picture = await open(
      media('assets/frame_counter/counter_10fps.gif', MediaKind.animatedImage),
    );
    final image = await picture.frameAt(Duration.zero, 64);
    picture.dispose();
    await pumpEventQueue();
    expect((await image.toByteData())!.lengthInBytes, 64 * 64 * 4);
    image.dispose();
  });
}
