import 'dart:math' as math;

import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

void main() {
  const step = Duration(milliseconds: 10);

  void run(MediaLevelBlobs blobs, Duration time) {
    for (var at = Duration.zero; at < time; at += step) {
      blobs.advance(step);
    }
  }

  const loud = MediaPlaybackLevel(1, bands: [1, 0.5, 0, 0, 0, 0]);

  group('V-42, P-51: spectrum', () {
    late MediaLevelBlobs blobs;
    setUp(() {
      blobs = const MediaLevelLook.spectrum().start(random: math.Random(1));
    });

    test('nothing at rest', () {
      expect(blobs.shapes, isEmpty);
      expect(blobs.isStill, isTrue);
    });

    test('half way in, half of what playing adds', () {
      blobs
        ..listen(
          const MediaPlaybackLevel(0.1, bands: [0, 0, 0, 0, 0, 0]),
          playing: true,
        )
        ..advance(const Duration(milliseconds: 60));
      final node = blobs.shapes.first.nodes.first;
      expect(node.radius, closeTo(22 + 1.98 * 0.5, 1e-9));
    });

    test('settled on a loud sound: 26 at most, each band moves its corner', () {
      blobs.listen(loud, playing: true);
      run(blobs, const Duration(milliseconds: 200));
      final shapes = blobs.shapes;
      expect(shapes, hasLength(2));
      final corners = [for (final node in shapes.first.nodes) node.radius];
      expect(corners[0], closeTo(26 + 4.32, 1e-6));
      expect(corners[1], closeTo(26, 1e-6));
      expect(corners[2], closeTo(26 + 2.16, 1e-6));
      expect(corners[4], closeTo(26, 1e-6));
      expect([
        for (final node in shapes.last.nodes) node.radius,
      ], everyElement(closeTo(26, 1e-6)));
      // The second is a sixth of a turn on.
      expect(
        shapes.last.nodes.first.degrees - shapes.first.nodes.first.degrees,
        closeTo(60, 1e-9),
      );
      expect(shapes.first.opacity, 61 / 255);
    });

    test('it turns 0.6 degrees in each 16 ms', () {
      blobs
        ..listen(loud, playing: true)
        ..advance(const Duration(milliseconds: 160));
      expect(blobs.shapes.first.nodes.first.degrees, closeTo(6, 1e-9));
    });

    // How far each corner of both blobs is out.
    List<double> corners() => [
      for (final shape in blobs.shapes)
        for (final node in shape.nodes) node.radius,
    ];

    test('in silence it does not stand: its corners reach out anew all the '
        'while, though nothing more is told', () {
      blobs.listen(MediaPlaybackLevel.silent, playing: true);
      run(blobs, const Duration(milliseconds: 400));
      for (var at = 0; at < 20; at++) {
        final before = corners();
        run(blobs, const Duration(milliseconds: 100));
        final after = corners();
        final moved = [
          for (final (index, radius) in after.indexed)
            (radius - before[index]).abs(),
        ].reduce(math.max);
        expect(moved, greaterThan(0.1), reason: 'after ${at * 100} ms');
        expect(after, everyElement(inInclusiveRange(23.98 - 2.2, 23.98 + 2.2)));
      }
    });

    test('it leaves once the item stops', () {
      blobs.listen(loud, playing: true);
      run(blobs, const Duration(milliseconds: 200));
      blobs.listen(MediaPlaybackLevel.silent, playing: false);
      expect(blobs.isStill, isFalse);
      run(blobs, const Duration(milliseconds: 220));
      expect(blobs.shapes, isEmpty);
      expect(blobs.isStill, isTrue);
    });
  });

  group('V-42, P-51: wandering', () {
    test('corners stay between the two radii; the size follows the level', () {
      final blobs = const MediaLevelLook.wandering().start(
        random: math.Random(1),
      )..listen(const MediaPlaybackLevel(1), playing: true);
      for (var frame = 0; frame < 300; frame++) {
        blobs.advance(const Duration(milliseconds: 16));
        for (final node in blobs.shapes.single.nodes) {
          expect(node.radius, inInclusiveRange(25, 28));
        }
      }
      expect(blobs.shapes.single.scale, 1);
    });

    test('silence keeps a floor: 0.88 and 0.45 of the rest', () {
      final blobs = const MediaLevelLook.wandering().start(
        random: math.Random(1),
      )..listen(MediaPlaybackLevel.silent, playing: true);
      run(blobs, const Duration(milliseconds: 300));
      expect(blobs.shapes.single.scale, closeTo(0.88 + 0.12 * 0.45, 1e-9));
    });

    test('it shrinks away after', () {
      final blobs = const MediaLevelLook.wandering().start(
        random: math.Random(1),
      )..listen(const MediaPlaybackLevel(1), playing: true);
      run(blobs, const Duration(milliseconds: 300));
      blobs.listen(MediaPlaybackLevel.silent, playing: false);
      run(blobs, const Duration(milliseconds: 300));
      expect(blobs.isStill, isTrue);
    });
  });

  test('V-42, P-51: swelling grows by half at the loudest', () {
    final blobs = const MediaLevelLook.swelling().start(random: math.Random(1))
      ..listen(const MediaPlaybackLevel(0.3), playing: true);
    expect(blobs.shapes, hasLength(2));
    expect(blobs.shapes.first.scale, 1);
    run(blobs, const Duration(seconds: 2));
    expect(blobs.shapes.first.scale, 1.5);
    for (final node in blobs.shapes.first.nodes) {
      expect(node.radius, inInclusiveRange(52 * 0.45, 52 * 0.5));
    }
    for (final node in blobs.shapes.last.nodes) {
      expect(node.radius, inInclusiveRange(46.8 * 0.45, 46.8 * 0.5));
    }
  });

  test('a waveform stands in for a level: the root of the loudest near', () {
    final waveform = Waveform.fromPeaks(const [4, 0, 0, 0, 16, 0, 0, 0]);
    double at(double share) =>
        MediaPlaybackLevel.ofWaveform(waveform, share).loudness;
    expect(at(0), closeTo(0.5, 1e-9));
    expect(at(2 / 8), 0);
    expect(at(3 / 8), 1);
    expect(at(1), 0);
    expect(
      MediaPlaybackLevel.ofWaveform(Waveform.fromPeaks(const [0]), 0).loudness,
      0,
    );
  });
}
