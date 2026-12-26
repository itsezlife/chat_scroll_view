/// What on the trim line of a voice message eases, on time of its own.
library;

import 'dart:math' as math;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

void main() {
  const spec = RecordPreviewSpec.android;
  const second = Duration(seconds: 1);
  Duration ms(int value) => Duration(milliseconds: value);

  // 55 bars over eleven seconds, five to a second.
  RecordStripFrame frame([RecordTrim? trim]) => RecordStripFrame.at(
    track: const Rect.fromLTWH(0, 0, 248, 32),
    line: RecordTrimLine(
      width: 248,
      duration: second * 11,
      spec: spec.trim,
      rules: RecordTrimRules.android,
      trim: trim,
    ),
    wave: spec.wave,
    textWidth: 30,
  );
  final heights = List<double>.filled(55, 0.5);

  RecordStripMotion motion([
    RecordTrimWaveSpec wave = const RecordTrimWaveSpec(),
  ]) =>
      RecordStripMotion(wave, random: math.Random(3))
        ..follow(frame(), heights: heights);

  void run(RecordStripMotion motion, int milliseconds) {
    for (var at = 0; at < milliseconds; at += 10) {
      motion.advance(ms(10));
    }
  }

  test('it starts as it is, with nothing on the move', () {
    final line = motion();
    expect(line.isMoving, isFalse);
    expect(line.barAt(0), (scale: 1.0, alpha: 1.0));
    expect(line.chipFull, 1);
    expect(line.chipShown, 1);
    expect(line.played, 0);
  });

  test('a bar that is cut shrinks and goes in a quarter of a second', () {
    final line = motion()
      ..follow(frame(RecordTrim(second * 2, second * 11)), heights: heights);
    expect(line.isMoving, isTrue);
    run(line, 120);
    final half = line.barAt(0);
    expect(half.alpha, inExclusiveRange(0, 0.5));
    expect(half.scale, inExclusiveRange(0.55, 1));
    expect(line.barAt(20), (scale: 1.0, alpha: 1.0));
    run(line, 140);
    expect(line.barAt(0).alpha, 0);
  });

  test('given back it grows past its height and settles', () {
    final line = motion()
      ..follow(frame(RecordTrim(second * 2, second * 11)), heights: heights);
    run(line, 300);
    line.follow(frame(), heights: heights);
    run(line, 210);
    expect(line.barAt(0).scale, greaterThan(1));
    run(line, 100);
    expect(line.barAt(0), (scale: 1.0, alpha: 1.0));
  });

  test('where it was, grains float for as long as it is cut', () {
    final line = motion()
      ..follow(frame(RecordTrim(second * 2, second * 11)), heights: heights);
    run(line, 1500);
    final grains = line.grains(frame(RecordTrim(second * 2, second * 11)));
    expect(grains, isNotEmpty);
    // The handle starts at 14 + 40 - 14.
    for (final grain in grains) {
      expect(grain.at.dx, lessThan(40 + 2));
      expect(grain.at.dy, inInclusiveRange(1, 31));
      expect(grain.alpha, inInclusiveRange(0, 0.65));
    }
    expect(line.isMoving, isTrue);
    line.follow(frame(), heights: heights);
    run(line, 1500);
    expect(line.grains(frame()), isEmpty);
    expect(line.isMoving, isFalse);
  });

  test('a preset without dust only fades what is cut', () {
    final cut = frame(RecordTrim(second * 2, second * 11));
    final line = motion(
      const RecordTrimWaveSpec(cutsToDust: false, cutAlpha: 0.4),
    )..follow(cut, heights: heights);
    run(line, 400);
    expect(line.barAt(0), (scale: 1.0, alpha: 0.4));
    expect(line.grains(cut), isEmpty);
    expect(line.isMoving, isFalse);
  });

  test('the time folds to its glyph and goes as the room does', () {
    final line = motion()
      ..follow(frame(RecordTrim(second * 2, second * 3)), heights: heights);
    run(line, 60);
    expect(line.chipShown, inExclusiveRange(0, 1));
    run(line, 300);
    expect(line.chipShown, 0);
    expect(line.chipFull, 0);
  });

  test('what is heard, held and pressed eases in and out', () {
    final line = motion()
      ..follow(
        frame(),
        heights: heights,
        isHeard: true,
        isPressed: true,
        held: RecordTrimHandle.end,
      );
    run(line, 400);
    expect(line.played, 1);
    expect(line.press, 1);
    expect(line.gripOf(RecordTrimHandle.end), 1);
    expect(line.gripOf(RecordTrimHandle.start), 0);
    line.follow(frame(), heights: heights);
    run(line, 400);
    expect((line.played, line.press, line.held), (0, 0, 0));
  });

  test('without motion it is where it goes at once', () {
    final cut = frame(RecordTrim(second * 2, second * 11));
    final line = motion()..follow(cut, heights: heights, isHeard: true);
    line.finish();
    expect(line.barAt(0).alpha, 0);
    expect(line.played, 1);
    expect(line.isMoving, isFalse);
    expect(line.grains(cut), isEmpty);
  });

  group('thrown away', () {
    RecordDust dust() => RecordDust.ofStrip(
      frame: frame(),
      heights: heights,
      wave: spec.wave,
      bin: const Offset(-23, 13),
      random: math.Random(5),
    );

    test('it crumbles from the bin on, in the first third of a second', () {
      final grains = dust();
      expect(grains.length, inInclusiveRange(300, 1500));
      expect(grains.stripFrom(Duration.zero), 0);
      expect(grains.stripFrom(ms(100)), inExclusiveRange(0, 1));
      expect(grains.stripFrom(ms(342)), 1);
    });

    test('all of it ends in the bin', () {
      final grains = dust();
      var near = 0;
      for (var i = 0; i < grains.length; i++) {
        expect(grains.grainAt(i, ms(1300)), isNull);
        final late = grains.grainAt(i, ms(700));
        if (late != null && (late.at - const Offset(-23, 13)).distance < 30) {
          near++;
        }
      }
      expect(near, greaterThan(20));
      expect(grains.times.shuts, lessThan(grains.times.isShut));
      expect(grains.times.isShut, lessThan(ms(1300)));
    });
  });
}
