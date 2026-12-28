/// What moves the level blob and the grains of a cancelled button.
library;

import 'dart:math' as math;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the level', () {
    test('rises and falls in the times given', () {
      final ease = RecordLevelEase(rise: 200, fall: 400)..advance(100, 1);
      expect(ease.value, closeTo(0.5, 1e-9));
      ease.advance(200, 1);
      expect(ease.value, 1);
      ease.advance(100, 0);
      expect(ease.value, closeTo(0.75, 1e-9));
      ease.advance(1000, 0);
      expect(ease.value, 0);
      ease.advance(10, 5);
      expect(ease.value, closeTo(0.05, 1e-9));
    });
  });

  group('a wave', () {
    final spec = ChatRecordStyle.android.waves.first;

    test('stays between its radii', () {
      final wave = RecordWave(spec, random: math.Random(1));
      for (var i = 0; i < 300; i++) {
        wave.advance(1 / 60, i / 300);
        final box = wave.path().getBounds();
        expect(box.longestSide, lessThan(2 * spec.maxRadius + 4));
        expect(box.shortestSide, greaterThan(2 * spec.minRadius - 6));
      }
    });

    test('grows with the level and is the same for the same dice', () {
      final a = RecordWave(spec, random: math.Random(3));
      final b = RecordWave(spec, random: math.Random(3));
      expect(a.scale, spec.restScale);
      a.advance(1, 1);
      b.advance(1, 1);
      expect(a.scale, closeTo(spec.restScale + spec.levelScale, 1e-9));
      expect(a.path().getBounds(), b.path().getBounds());
    });
  });

  group('the grains', () {
    RecordDust dust({double speed = 0}) => RecordDust.of(
      centre: Offset.zero,
      radius: 41,
      waveRadius: 50,
      bin: const Offset(-300, 0),
      speed: speed,
      random: math.Random(5),
    );

    test('start at the button and end in the bin', () {
      final it = dust();
      expect(it.length, inInclusiveRange(1400, 2400));
      var seen = 0;
      for (var i = 0; i < it.length; i++) {
        if (it.grainAt(i, const Duration(milliseconds: 60)) case final grain?) {
          expect(grain.at.distance, lessThan(80));
          seen++;
        }
      }
      expect(seen, greaterThan(100));
      Offset? last;
      for (var time = 0; time < 1200; time += 4) {
        last = it.grainAt(0, Duration(milliseconds: time))?.at ?? last;
      }
      expect((last! - const Offset(-300, 0)).distance, lessThan(12));
      for (var i = 0; i < it.length; i++) {
        expect(it.grainAt(i, const Duration(seconds: 2)), isNull);
      }
    });

    test('the bin shuts over the last of them', () {
      final RecordDust(:times) = dust();
      expect(times.shuts, lessThan(times.isShut));
      expect(times.isShut.inMilliseconds, inInclusiveRange(600, 900));
    });

    test('the button burns down from the side of the bin', () {
      final it = dust();
      final early = it.buttonAt(const Duration(milliseconds: 45));
      expect(early.alpha, inExclusiveRange(0, 1));
      expect(early.from, greaterThan(-it.reach));
      expect(it.buttonAt(const Duration(milliseconds: 240)).alpha, 0);
    });

    test('a throw carries it on, a slow finger does not', () {
      expect(dust(speed: -100).throwSpeed, 0);
      expect(dust(speed: 900).throwSpeed, 0);
      expect(dust(speed: -9000).throwSpeed, -2400);
      final thrown = dust(speed: -1000);
      const time = Duration(milliseconds: 50);
      expect(thrown.buttonAt(time).shift, closeTo(-50, 1e-9));
      expect(thrown.times.isShut, lessThan(dust().times.isShut));
    });
  });
}
