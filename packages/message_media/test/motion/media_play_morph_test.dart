import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

void main() {
  const morph = MediaPlayMorph();

  group('to pause', () {
    // The time is 500 t. The turn is 95 degrees in 384, then back by 5 in
    // 100; the outline is 100 ahead.
    for (final (t, degrees, shift, time) in [
      (0.0, 0.0, 1.0, 100.0),
      (0.384, 47.5, 0.616, 292.0),
      (0.768, 95.0, 0.232, 484.0),
      (0.868, 92.5, 0.132, 534.0),
      (0.98, 90.0, 0.02, 590.0),
      (1.0, 90.0, 0.0, 500.0),
    ]) {
      test('$t', () {
        final frame = morph.at(t, toPause: true);
        expect(frame.degrees, closeTo(degrees, 0.01));
        expect(frame.shift, closeTo(shift, 1e-9));
        expect(frame.time, closeTo(time, 1e-9));
      });
    }
  });

  group('to play', () {
    // The time runs from 500 to 0: 90 degrees down past 0 to -5, then up.
    for (final (t, degrees, shift, time) in [
      (0.0, 90.0, 0.0, 500.0),
      (0.416, 42.5, 0.416, 292.0),
      (0.8, -5.0, 0.8, 100.0),
      (0.9, -2.5, 0.9, 50.0),
      (1.0, 0.0, 1.0, 0.0),
    ]) {
      test('$t', () {
        final frame = morph.at(t, toPause: false);
        expect(frame.degrees, closeTo(degrees, 0.01));
        expect(frame.shift, closeTo(shift, 1e-9));
        expect(frame.time, closeTo(time, 1e-9));
      });
    }
  });

  test('at rest it is a triangle to the right, or two upright bars', () {
    const size = Size(44, 44);
    final play = morph.glyphOf(morph.restingAt(pause: false), size);
    final pause = morph.glyphOf(morph.restingAt(pause: true), size);
    const centre = Offset(22, 22);
    expect(play.contains(centre), isTrue);
    expect(play.contains(const Offset(17, 28)), isTrue);
    expect(play.contains(const Offset(28, 28)), isFalse);
    expect(pause.contains(centre), isFalse);
    expect(pause.contains(const Offset(18, 28)), isTrue);
    expect(pause.contains(const Offset(26, 16)), isTrue);
  });

  test('a glyph is as large as its control', () {
    final frame = morph.restingAt(pause: true);
    final small = morph.glyphOf(frame, const Size(44, 44)).getBounds();
    final large = morph.glyphOf(frame, const Size(88, 88)).getBounds();
    expect(large.width, closeTo(small.width * 2, 0.01));
  });
}
