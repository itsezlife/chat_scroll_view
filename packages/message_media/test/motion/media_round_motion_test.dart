/// The motion of a round video's row as table tests: its growth, its ring,
/// the marks beside its time and the marks of a scan.
///
/// **Seam:** the frame functions alone (`MediaRoundGeometry.at`,
/// `MediaRoundMotion.advance`, `MediaRoundRingLook.frameOf`,
/// `MediaRoundBars.levelsAt`, `MediaRoundScanLook.markAlphas`). Every
/// expected value is worked out by hand from the values in the looks.
library;

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

Matcher _near(double value) => closeTo(value, 1e-6);

const _ms = Duration(milliseconds: 1);

void main() {
  group('growth', () {
    // An outgoing round of 230 with its button 12 beside it, growing to 356.
    const at = MediaRoundGeometry.new;
    MediaRoundGeometry frame(double growth, {bool isOutgoing = true}) => at(
      look: MediaRoundRowLook.android,
      idle: 230,
      grown: 356,
      growth: growth,
      standsRight: isOutgoing,
      hasButton: true,
    );

    for (final (growth, width, circle, clock, button, alpha) in [
      // growth, block, circle, clock's left, button's left, its opacity
      (0.0, 274.0, const Rect.fromLTWH(44, 0, 230, 230), 48.0, 0.0, 1.0),
      (.25, 294.5, const Rect.fromLTWH(33, 0, 261.5, 261.5), 43.3, -11.0, .75),
      (.5, 315.0, const Rect.fromLTWH(22, 0, 293, 293), 38.6, -22.0, .5),
      (.75, 335.5, const Rect.fromLTWH(11, 0, 324.5, 324.5), 33.9, -33.0, .25),
      (1.0, 356.0, const Rect.fromLTWH(0, 0, 356, 356), 29.2, -44.0, 0.0),
    ]) {
      test('V-42, P-53: $growth of the way, outgoing', () {
        final it = frame(growth);
        expect(it.size.width, _near(width));
        expect(it.circle.left, _near(circle.left));
        expect(it.circle.width, _near(circle.width));
        expect(it.circle.height, _near(circle.height));
        expect(it.clockLeft, _near(clock));
        expect(it.button!.left, _near(button));
        expect(it.button!.bottom, _near(circle.height));
        expect(it.buttonOpacity, _near(alpha));
      });
    }

    test('an incoming one grows to the right, its button after it, its time '
        'still', () {
      final rest = frame(0, isOutgoing: false);
      expect(rest.circle, const Rect.fromLTWH(0, 0, 230, 230));
      expect(rest.button, const Rect.fromLTWH(242, 198, 32, 32));
      expect(rest.clockLeft, 4);
      final grown = frame(1, isOutgoing: false);
      expect(grown.circle, const Rect.fromLTWH(0, 0, 356, 356));
      expect(grown.button!.left, 368);
      expect(grown.clockLeft, 4);
    });

    test('without a button the block is the circle', () {
      final it = at(
        look: MediaRoundRowLook.android,
        idle: 230,
        grown: 230,
        growth: 0,
        standsRight: true,
        hasButton: false,
      );
      expect(it.size, const Size.square(230));
      expect(it.button, isNull);
      expect(it.circle.left, 0);
    });
  });

  group('the ring', () {
    const look = MediaRoundRingLook.android;
    MediaRoundMotion run(
      MediaRoundMotion from,
      int ms, {
      bool isActive = true,
      bool isPaused = false,
      bool isHeld = false,
      double progress = .5,
    }) => from.advance(
      _ms * ms,
      look: look,
      isActive: isActive,
      isPaused: isPaused,
      isHeld: isHeld,
      progress: progress,
    );

    final playing = run(MediaRoundMotion.rest, 0);

    for (final (ms, p, inset, stroke, track, knob, alpha) in [
      // of 220 ms: the line's inset, its stroke, the track, the knob
      (0, 0.0, 5.5, 3.0, 0.0, 3.0, 0.0),
      (55, .25, 19.25, 3.375, .075, 7.296875, .859375),
      (110, .5, 23.5, 3.75, .15, 8.625, 1.0),
      (165, .75, 22.75, 4.125, .225, 8.390625, 1.0),
      (220, 1.0, 21.5, 4.5, .3, 8.0, 1.0),
      (400, 1.0, 21.5, 4.5, .3, 8.0, 1.0),
    ]) {
      test('V-30, P-28: $ms ms after a pause', () {
        final it = look.frameOf(run(playing, ms, isPaused: true));
        expect(it.inset, _near(inset));
        expect(it.stroke, _near(stroke));
        expect(it.trackOpacity, _near(track));
        expect(it.knobRadius, _near(knob));
        expect(it.knobOpacity, _near(alpha));
        expect(it.shadeOpacity, _near(p * 40 / 255));
      });
    }

    for (final (ms, inset, stroke) in [
      (0, 21.5, 4.5),
      (75, 13.5, 3.75),
      (150, 5.5, 3.0),
    ]) {
      test('V-30, P-28: $ms ms after it goes on', () {
        final paused = run(playing, 220, isPaused: true);
        final it = look.frameOf(run(paused, ms));
        expect(it.inset, _near(inset));
        expect(it.stroke, _near(stroke));
      });
    }

    test('V-30: its knob is larger while it is held, within 150 ms', () {
      final paused = run(playing, 220, isPaused: true);
      final half = run(paused, 75, isPaused: true, isHeld: true);
      expect(look.frameOf(half).knobRadius, _near(9.5));
      final held = run(half, 75, isPaused: true, isHeld: true);
      expect(look.frameOf(held).knobRadius, _near(11));
      final free = run(held, 150, isPaused: true);
      expect(look.frameOf(free).knobRadius, _near(8));
    });

    test(
      'it stays 150 ms after the item left, full if it was near its end',
      () {
        final early = run(playing, 75, isActive: false, progress: 0);
        expect(look.frameOf(early).opacity, _near(.5));
        expect(look.frameOf(early).sweep, _near(.5));
        final late = run(
          run(playing, 0, progress: .95),
          75,
          isActive: false,
          progress: 0,
        );
        expect(look.frameOf(late).sweep, 1);
        expect(run(early, 75, isActive: false).isAtRest, isTrue);
      },
    );

    test('V-30: held over the seam the old arc goes as the new comes', () {
      final before = run(playing, 0, isPaused: true, progress: .98);
      final over = run(before, 0, isPaused: true, isHeld: true, progress: .02);
      expect(over.crossed, isTrue);
      final half = run(over, 75, isPaused: true, isHeld: true, progress: .03);
      expect(half.crossed, isFalse);
      final it = look.frameOf(half);
      expect(it.sweep, _near(.03));
      expect(it.leavingSweep, _near(.98));
      expect(it.leavingOpacity, _near(.5));
      final done = look.frameOf(
        run(half, 75, isPaused: true, isHeld: true, progress: .03),
      );
      expect(done.leavingOpacity, 0);
    });

    test('a frame that comes late moves no further than its end', () {
      final it = run(playing, 5000, isPaused: true);
      expect(look.frameOf(it).inset, _near(21.5));
      bool settled({required bool isPaused, double? progress}) => it.isSettled(
        look,
        isActive: true,
        isPaused: isPaused,
        progress: progress ?? it.progress,
      );
      expect(settled(isPaused: true), isTrue);
      expect(settled(isPaused: false), isFalse);
      expect(settled(isPaused: true, progress: it.progress + .1), isFalse);
    });

    test('V-30: the other platforms at play, at a pause and held', () {
      for (final (look, playing, paused, held) in [
        // inset, stroke, track / knob
        (MediaRoundRingLook.ios, (6.0, 4.0, 0.0), (24.0, 5.0, 8.0), 8.0),
        (MediaRoundRingLook.desktop, (4.5, 3.0, 0.0), (18.0, 5.0, 8.0), 11.0),
        (MediaRoundRingLook.web, (3.75, 3.5, .3), (3.75, 3.5, 0.0), 0.0),
      ]) {
        MediaRoundMotion to(
          MediaRoundMotion from, {
          bool isPaused = false,
          bool isHeld = false,
        }) => from.advance(
          const Duration(seconds: 1),
          look: look,
          isActive: true,
          isPaused: isPaused,
          isHeld: isHeld,
          progress: .5,
        );
        final plays = to(MediaRoundMotion.rest);
        final rests = to(plays, isPaused: true);
        final a = look.frameOf(plays);
        final b = look.frameOf(rests);
        final c = look.frameOf(to(rests, isPaused: true, isHeld: true));
        expect(a.inset, _near(playing.$1));
        expect(a.stroke, _near(playing.$2));
        expect(a.trackOpacity, _near(playing.$3));
        expect(b.inset, _near(paused.$1));
        expect(b.stroke, _near(paused.$2));
        expect(b.knobRadius, _near(paused.$3));
        expect(c.knobRadius, _near(held));
      }
    });
  });

  group('the marks beside the time', () {
    test('V-42, P-54: the bars move up and down, each at its own pace', () {
      const bars = MediaRoundBars.android;
      List<double> at(int ms) => bars.levelsAt(_ms * ms);
      expect(at(0), [_near(.47), _near(0), _near(.32)]);
      // .47 + 150/300; 150/310; .32 + 150/320
      expect(at(150), [_near(.97), _near(150 / 310), _near(.78875)]);
      // Past the top they come back: 2 - (.47 + 1), 300/310, 2 - 1.2575
      expect(at(300), [_near(.53), _near(300 / 310), _near(.7425)]);
      // And past the bottom again: .47 + 2 is .47
      expect(at(600)[0], _near(.47));
    });

    test('V-42, P-54: the dot gives way to the bars within 150 ms', () {
      MediaRoundMotion run(MediaRoundMotion from, int ms, {bool bars = true}) =>
          from.advance(
            _ms * ms,
            look: MediaRoundRingLook.android,
            isActive: bars,
            isPaused: false,
            isHeld: false,
            progress: 0,
            showsBars: bars,
          );
      expect(run(MediaRoundMotion.rest, 75).bars, _near(.5));
      final all = run(MediaRoundMotion.rest, 150);
      expect(all.bars, 1);
      expect(all.playedFor, _ms * 50);
      expect(run(all, 75, bars: false).bars, _near(.5));
    });
  });

  group('the marks of a scan', () {
    const look = MediaRoundScanLook.android;
    for (final (ms, first, second, third) in [
      // of an 800 ms run; the first rises and falls over 0 to .6, the next
      // .2 later, the last .4
      (0, 0.0, 0.0, 0.0),
      (80, .5, 0.0, 0.0),
      (160, 1.0, 0.0, 0.0),
      (240, 1.0, .5, 0.0),
      (400, .5, 1.0, .5),
      (480, 0.0, 1.0, 1.0),
      (560, 0.0, .5, 1.0),
      (720, 0.0, 0.0, .5),
      (800, 0.0, 0.0, 0.0),
      (960, 1.0, 0.0, 0.0),
    ]) {
      test('V-30, P-28: $ms ms in', () {
        expect(look.markOpacities(_ms * ms), [
          _near(first),
          _near(second),
          _near(third),
        ]);
      });
    }

    test('they stand three quarters of the way to the side held', () {
      expect(look.marksAt(const Size.square(356), forward: true), [
        const Offset(277, 162),
        const Offset(295, 162),
        const Offset(313, 162),
      ]);
      final back = look.marksAt(const Size.square(356), forward: false);
      expect(back.first.dx, _near(89 - 10));
      expect(
        look.textAt(const Size.square(356), forward: true),
        const Offset(299, 209),
      );
      expect(
        look.textAt(const Size.square(356), forward: false),
        const Offset(57, 209),
      );
    });
  });
}
