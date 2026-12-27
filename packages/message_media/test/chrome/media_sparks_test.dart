/// The sparks off something that burns down, at a moment.
///
/// **Seam:** `MediaSparks`: told how much time passed, asked where they are.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

void main() {
  group('sparks', () {
    const step = Duration(microseconds: 16667);
    const look = MediaSparkLook(
      most: 10,
      perStep: 4,
      speed: (min: 60, max: 60),
      life: (min: 0.5, max: 0.5),
      spread: (from: 0, to: 0),
    );

    test('so many start in a step, and no more than the most', () {
      final sparks = MediaSparks(look, random: math.Random(1))
        ..advance(step, from: Rect.zero);
      expect(sparks.length, 4);
      sparks
        ..advance(step, from: Rect.zero)
        ..advance(step, from: Rect.zero)
        ..advance(step, from: Rect.zero);
      expect(sparks.length, 10);
    });

    test('as many start in a second whatever the frame rate', () {
      const sparse = MediaSparkLook(
        most: 500,
        perStep: 1,
        speed: (min: 1, max: 1),
        life: (min: 9, max: 9),
      );
      final slow = MediaSparks(sparse);
      final fast = MediaSparks(sparse);
      for (var i = 0; i < 60; i++) {
        slow.advance(step, from: Rect.zero);
      }
      for (var i = 0; i < 120; i++) {
        fast.advance(step ~/ 2, from: Rect.zero);
      }
      expect(slow.length, closeTo(60, 1));
      expect(fast.length, closeTo(60, 1));
    });

    test('those of a step start along the way the burning end went', () {
      const trailing = MediaSparkLook(
        most: 9,
        perStep: 3,
        speed: (min: 0, max: 0),
        life: (min: 9, max: 9),
        trails: true,
      );
      final sparks = MediaSparks(trailing)
        ..advance(step, from: Offset.zero & Size.zero)
        ..advance(step, from: const Offset(6, 3) & Size.zero);
      expect(sparks.sparks.map((spark) => spark.at), const [
        Offset.zero,
        Offset.zero,
        Offset.zero,
        Offset(2, 1),
        Offset(4, 2),
        Offset(6, 3),
      ]);
    });

    test('the look says how many steps a second has', () {
      const dense = MediaSparkLook(
        most: 500,
        perStep: 1,
        steps: 90,
        speed: (min: 1, max: 1),
        life: (min: 9, max: 9),
      );
      final sparks = MediaSparks(dense);
      for (var i = 0; i < 60; i++) {
        sparks.advance(step, from: Rect.zero);
      }
      expect(sparks.length, closeTo(90, 1));
    });

    test('one flies its way at its speed and goes out', () {
      final sparks = MediaSparks(look, random: math.Random(1))
        ..advance(step, from: const Offset(5, 5) & Size.zero, heading: 0)
        ..advance(const Duration(milliseconds: 100));
      final spark = sparks.sparks.first;
      expect(spark.at.dx, closeTo(5 + 6, 1.1));
      expect(spark.at.dy, closeTo(5, 1e-6));
      expect(spark.alpha, closeTo(0.8, 0.05));
      for (var i = 0; i < 5; i++) {
        sparks.advance(const Duration(milliseconds: 100));
      }
      expect(sparks.length, 0);
    });

    test('a pause of the frames throws none of them across the screen', () {
      final sparks = MediaSparks(
        const MediaSparkLook(
          most: 50,
          speed: (min: 100, max: 100),
          life: (min: 9, max: 9),
        ),
      )..advance(const Duration(seconds: 5), from: Rect.zero);
      expect(sparks.length, lessThanOrEqualTo(50));
      for (final spark in sparks.sparks) {
        expect(spark.at.distance, lessThan(30));
      }
    });
  });
}
