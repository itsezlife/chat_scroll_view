/// Where every part of the record control is, by the finger's way and the
/// time: the tables of the pure frame functions.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

Duration ms(int value) => Duration(milliseconds: value);

void main() {
  const style = ChatRecordStyle.android;
  final spec = style.lock!;
  final there = ms(5000);

  RecordMoment held({
    double cancel = 0,
    double lift = 0,
    double level = 0,
    Duration? age,
    Duration clock = Duration.zero,
    bool isOutside = false,
  }) => RecordMoment(
    age: age ?? there,
    cancel: cancel,
    lift: lift,
    level: level,
    isOutside: isOutside,
    rowWidth: 370,
    clock: clock,
  );

  RecordMoment locked(int time, {double lift = 1, double cancel = 0}) =>
      RecordMoment(
        age: there,
        lockedFor: ms(time),
        lift: lift,
        cancel: cancel,
        rowWidth: 370,
      );

  RecordMoment left(RecordLeaving how, int time) => RecordMoment(
    age: there,
    lockedFor: there,
    rowWidth: 370,
    leaving: how,
    leftFor: ms(time),
  );

  group('the circle', () {
    // 35 % of a row of 370 is 129.5, less than the limit of 140.
    for (final (cancel, x, radius) in [
      (0.0, 0.0, 41.0),
      (0.25, -32.375, 37.925),
      (0.5, -64.75, 34.85),
      (0.75, -97.125, 31.775),
      (1.0, -129.5, 28.7),
    ]) {
      test('slid by $cancel', () {
        final frame = RecordCircleFrame.at(held(cancel: cancel), style);
        expect(frame.centre.dx, closeTo(x, 1e-9));
        expect(frame.centre.dy, 0);
        expect(frame.radius, closeTo(radius, 1e-9));
      });
    }

    test('a wide row slides it by the limit', () {
      const moment = RecordMoment(
        age: Duration(seconds: 5),
        cancel: 1,
        rowWidth: 900,
      );
      expect(RecordCircleFrame.at(moment, style).centre.dx, -140);
    });

    for (final (level, radius) in [(0.0, 41.0), (0.5, 56.0), (1.0, 71.0)]) {
      test('at a level of $level', () {
        final frame = RecordCircleFrame.at(held(level: level), style);
        expect(frame.radius, closeTo(radius, 1e-9));
      });
    }

    test('it comes in with a dip', () {
      double at(int time) =>
          RecordCircleFrame.at(held(age: ms(time)), style).radius;
      expect(at(0), 0);
      // Decelerating: at 0.5 of the way after 88 ms, at 0.75 after 150.
      expect(at(88), closeTo(41, 0.2));
      expect(at(150), closeTo(36.9, 1e-6));
      expect(at(300), 41);
    });

    test('sent, it grows and goes', () {
      RecordCircleFrame at(int time) =>
          RecordCircleFrame.at(left(RecordLeaving.sent, time), style);
      expect(at(0).radius, 41);
      expect(at(216).radius, closeTo(57, 1e-6));
      expect(at(216).alpha, 1);
      expect(at(288).alpha, closeTo(0.5, 1e-6));
      expect(at(360).radius, 0);
      expect(at(360).alpha, 0);
    });

    test('its glyph becomes the send in 150 ms', () {
      double at(int time) => RecordCircleFrame.at(locked(time), style).toSend;
      expect(RecordCircleFrame.at(held(), style).toSend, 0);
      expect(at(0), 0);
      expect(at(75), 0.5);
      expect(at(150), 1);
      expect(
        RecordCircleFrame.at(locked(150), style).sendScale,
        closeTo(1.1, 1e-9),
      );
    });

    test('the waves go with the slide', () {
      double at(double cancel) =>
          RecordCircleFrame.at(held(cancel: cancel), style).waveScale;
      expect(at(0), 1);
      expect(at(0.3), closeTo(1, 1e-9));
      expect(at(0.65), closeTo(0.5, 1e-9));
      expect(at(1), 0);
    });

    test('locked off the middle, it goes back', () {
      double at(int time) =>
          RecordCircleFrame.at(locked(time, cancel: 0.5), style).centre.dx;
      expect(at(0), closeTo(-64.75, 1e-9));
      expect(at(100), closeTo(-32.375, 1e-9));
      expect(at(200), 0);
    });

    test('only a platform that warns turns it outside', () {
      final outside = held(isOutside: true);
      expect(RecordCircleFrame.at(outside, style).isOutside, isFalse);
      expect(
        RecordCircleFrame.at(outside, ChatRecordStyle.desktop).isOutside,
        isTrue,
      );
    });

    test('where it follows the finger up, it does', () {
      final frame = RecordCircleFrame.at(held(lift: 0.5), ChatRecordStyle.ios);
      expect(frame.centre.dy, -52.5);
    });
  });

  group('the lock', () {
    RecordLockFrame at(RecordMoment moment) =>
        RecordLockFrame.at(moment, style, spec);

    for (final (lift, top, bottom) in [
      (0.0, -124.0, -60.0),
      // The first 5 of the 57 are slack.
      (5 / 57, -124.0, -60.0),
      (31 / 57, -145.5, -95.5),
      (44 / 57, -156.25, -113.25),
      (1.0, -167.0, -131.0),
    ]) {
      test('lifted by $lift', () {
        final frame = at(held(lift: lift));
        expect(frame.pill.top, closeTo(top, 1e-9));
        expect(frame.pill.bottom, closeTo(bottom, 1e-9));
        expect(frame.pill.width, 36);
        expect(frame.turn, closeTo(9 * spec.liftAt(lift), 1e-9));
        expect(frame.isPause, isFalse);
      });
    }

    test('shut, it snaps, goes down and becomes the pause', () {
      expect(at(locked(0)).pill.top, -167);
      expect(at(locked(100)).pill.top, -167);
      // Shut for long enough to be seen; the slack ends the way early.
      expect(at(locked(265)).pill.top, closeTo(-131.5, 0.5));
      expect(at(locked(375)).pill.top, greaterThan(-98));
      expect(at(locked(385)).pill.top, -96);
      final settled = at(locked(450));
      expect(settled.pill, const Rect.fromLTWH(-18, -96, 36, 36));
      expect(settled.turn, 0);
      expect(settled.morph, 1);
      expect(settled.gap, closeTo(1.66, 1e-9));
      expect(settled.keyhole, 0);
      expect(settled.shackleAlpha, 0);
      expect(settled.isPause, isTrue);
      expect(settled.body.size, const Size(12, 12));
    });

    test('open, the keyhole is there and the bars are not', () {
      final frame = at(held());
      expect(frame.keyhole, 2);
      expect(frame.gap, 0);
      expect(frame.body.size, const Size(16, 16));
    });

    test('the arrow sways and goes as the finger lifts', () {
      expect(at(held()).chevronAlpha, closeTo(1, 1e-9));
      expect(at(held(lift: 29 / 57)).chevronAlpha, 0);
      expect(at(locked(0)).chevronAlpha, 0);
      final low = at(held()).chevronY;
      final high = at(held(clock: ms(1000))).chevronY;
      expect(low - high, 5);
    });

    test('hidden by a slide, it is small and low', () {
      const moment = RecordMoment(
        age: Duration(seconds: 5),
        cancel: 0.5,
        lockShown: 0.25,
        rowWidth: 370,
      );
      expect(at(moment).scale, 0.25);
      expect(at(moment).pill.top, -124 + 72 * 0.75);
    });

    test('sent, it goes with the button', () {
      expect(at(left(RecordLeaving.sent, 216)).pill.top, -96 + 24);
      expect(at(left(RecordLeaving.sent, 360)).scale, 0);
    });

    test('cancelled, it fades', () {
      expect(at(left(RecordLeaving.cancelled, 0)).alpha, 1);
      expect(at(left(RecordLeaving.cancelled, 160)).alpha, 0);
    });
  });

  group('the row', () {
    RecordRowFrame at(RecordMoment moment) => RecordRowFrame.at(moment, style);

    test('the dot breathes', () {
      final full = at(held(age: ms(1300)));
      expect(full.dotRadius, closeTo(5, 1e-9));
      expect(full.dotAlpha, closeTo(1, 1e-9));
      expect(full.glowRadius, closeTo(8.75, 1e-9));
      expect(full.glowAlpha, closeTo(0.16, 1e-9));
      final low = at(held(age: ms(1950)));
      expect(low.dotRadius, closeTo(4.25, 1e-9));
      expect(low.dotAlpha, closeTo(0.6, 1e-9));
      expect(low.glowAlpha, closeTo(0, 1e-9));
    });

    test('it comes from the end and goes there as it is sent', () {
      expect(at(held(age: Duration.zero)).shift, 20);
      expect(at(held(age: Duration.zero)).alpha, 0);
      expect(at(held(age: ms(150))).shift, 0);
      expect(at(left(RecordLeaving.sent, 75)).shift, closeTo(20, 1e-9));
      expect(at(left(RecordLeaving.sent, 150)).shift, 40);
      expect(at(left(RecordLeaving.sent, 150)).alpha, 0);
    });

    test('sent, the dot waits for the button in its place', () {
      expect(at(left(RecordLeaving.sent, 200)).dotRadius, greaterThan(4));
      expect(at(left(RecordLeaving.sent, 350)).dotRadius, 0);
      final back = RecordButtonFrame.leading(
        left(RecordLeaving.sent, 275),
        style,
        const RecordBinTimes(),
      );
      expect(back.alpha, closeTo(0.5, 1e-9));
      expect(back.scale, closeTo(0.5, 1e-9));
    });

    test('cancelled, the dot is the bin at once', () {
      expect(at(left(RecordLeaving.cancelled, 0)).dotRadius, 0);
      expect(at(left(RecordLeaving.cancelled, 150)).shift, -6);
    });
  });

  group('the words', () {
    // Words of 120 with the action's own word 70 in, an action of 50.
    RecordHintFrame at(RecordMoment moment, {double? wordAt = 70}) =>
        RecordHintFrame.at(
          moment,
          style,
          room: 280,
          hintWidth: 120,
          cancelWidth: 50,
          wordAt: wordAt,
        );

    test('stand right of the middle and sway by 6', () {
      expect(at(held()).hintX, 107);
      expect(at(held(clock: ms(500))).hintX, 101);
      expect(at(held(clock: ms(1000))).hintX, 95);
      expect(at(held()).cancelAlpha, 0);
    });

    for (final (cancel, x, alpha) in [
      (0.25, 83.5, 0.75),
      (0.5, 66.0, 0.5),
      (1.0, 31.0, 0.0),
    ]) {
      test('slid by $cancel', () {
        final frame = at(held(cancel: cancel));
        expect(frame.hintX, closeTo(x, 1e-9));
        expect(frame.hintAlpha, closeTo(alpha, 1e-9));
      });
    }

    test('their word goes to the middle and is the action', () {
      final start = at(locked(0));
      expect(start.cancelX, start.hintX + 70);
      final half = at(locked(150));
      expect(half.cancelX, closeTo((171 + 115) / 2, 1e-9));
      expect(half.cancelX, closeTo(half.hintX + 70, 1e-9));
      expect(half.hintAlpha, closeTo(0.5, 1e-9));
      final there = at(locked(300));
      expect(there.cancelX, 115);
      expect(there.cancelAlpha, 1);
      expect(there.hintAlpha, 0);
    });

    test('without the word they pass each other', () {
      final half = at(locked(150), wordAt: null);
      expect(half.cancelX, 115);
      expect(half.hintY, closeTo(6, 1e-9));
      expect(half.cancelY, closeTo(-6, 1e-9));
    });
  });

  group('the bin', () {
    const times = RecordBinTimes(
      shuts: Duration(milliseconds: 600),
      isShut: Duration(milliseconds: 700),
    );
    RecordBinFrame at(int time) =>
        RecordBinFrame.at(ms(time), style, times, dotRadius: 5);

    test('grows out of the dot', () {
      expect(at(0).dotRadius, 5);
      expect(at(0).dotAlpha, 1);
      expect(at(0).alpha, 0);
      expect(at(240).dotAlpha, 0);
      expect(at(240).alpha, 1);
      expect(at(240).scale, closeTo(1, 1e-9));
    });

    test('opens, leans, shuts and turns away', () {
      expect(at(60).lid, 0);
      expect(at(230).lid, 1);
      expect(at(230).lean, 12);
      expect(at(650).lid, 0.5);
      expect(at(700).lid, 0);
      expect(at(700).lean, 0);
      expect(times.swaps, ms(670));
      expect(times.freesRow, ms(480));
      expect(at(930).alpha, 0);
      expect(at(930).outTurn, 20);
    });
  });

  group("the composer's own buttons", () {
    test('the record button gives way and comes back', () {
      double at(RecordMoment moment) =>
          RecordButtonFrame.record(moment, style).alpha;
      expect(at(RecordMoment.none), 1);
      expect(at(held(age: Duration.zero)), 1);
      expect(at(held(age: ms(150))), 0);
      expect(at(left(RecordLeaving.sent, 200)), 0);
      expect(at(left(RecordLeaving.sent, 350)), 1);
      expect(at(left(RecordLeaving.cancelled, 60)), 0);
      expect(at(left(RecordLeaving.cancelled, 260)), 1);
    });

    test('without a circle it never goes', () {
      final frame = RecordButtonFrame.record(held(), ChatRecordStyle.web);
      expect(frame.alpha, 1);
    });

    test('the leading one turns in after the bin', () {
      const times = RecordBinTimes();
      RecordButtonFrame at(int time) => RecordButtonFrame.leading(
        left(RecordLeaving.cancelled, time),
        style,
        times,
      );
      expect(at(times.swaps.inMilliseconds).alpha, 0);
      expect(at(times.swaps.inMilliseconds).turn, -20);
      expect(at(665).alpha, 1);
      expect(at(665).turn, closeTo(0, 1e-9));
      expect(at(665).scale, closeTo(1, 1e-9));
    });
  });

  group('TB-04 taken back', () {
    // Slow at both ends: a half of the way at 75, a quarter at 50.
    RecordMoment back(int time, {int came = 5000}) => RecordMoment(
      age: ms(came + time),
      rowWidth: 370,
      leaving: RecordLeaving.takenBack,
      leftFor: ms(time),
    );
    const times = RecordBinTimes();

    test('the circle goes through the dip it came by', () {
      double at(int time, {int came = 5000}) =>
          RecordCircleFrame.at(back(time, came: came), style).radius;
      expect(at(0), 41);
      expect(at(50), closeTo(41 * 0.9, 1e-9));
      expect(at(75), closeTo(41, 1e-9));
      expect(at(100), closeTo(41 * 0.5, 1e-9));
      expect(at(150), 0);
      final frame = RecordCircleFrame.at(back(50), style);
      expect(frame.alpha, 1);
      expect(frame.waveScale, 0);
      // From where it was: 100 of 300 on its way in is 5/9.
      expect(
        at(0, came: 100),
        RecordCircleFrame.at(held(age: ms(100)), style).radius,
      );
      expect(at(75, came: 100), closeTo(41 * 5 / 9, 1e-9));
    });

    test('the lock goes with it', () {
      RecordLockFrame at(int time) =>
          RecordLockFrame.at(back(time), style, spec);
      expect(at(0).scale, 1);
      expect(at(0).alpha, 1);
      expect(at(75).scale, closeTo(0.5, 1e-9));
      expect(at(75).alpha, closeTo(0.5, 1e-9));
      expect(at(150).scale, 0);
    });

    test('the time fades where it is, then the text is there', () {
      RecordRowFrame at(int time, {int came = 5200}) =>
          RecordRowFrame.at(back(time, came: came), style);
      expect(at(0).alpha, 1);
      expect(at(37).alpha, closeTo(0.5, 0.02));
      expect(at(37).shift, 0);
      expect(at(37).timeScale, 1);
      expect(at(75).alpha, 0);
      expect(at(40, came: 60).shift, at(0, came: 60).shift);
      double text(int time) =>
          RecordButtonFrame.field(back(time), style, times).alpha;
      expect(text(75), 0);
      expect(text(150), 1);
    });

    test('the dot shrinks and the button in its place grows', () {
      double dot(int time) => RecordRowFrame.at(back(time), style).dotRadius;
      expect(dot(150), 0);
      final still = held(age: ms(5075));
      expect(
        dot(75),
        closeTo(RecordRowFrame.at(still, style).dotRadius / 2, 1e-9),
      );
      RecordButtonFrame button(int time) =>
          RecordButtonFrame.leading(back(time), style, times);
      expect(button(75).scale, closeTo(0.5, 1e-9));
      expect(button(75).turn, 0);
      expect(button(150).scale, 1);
      expect(button(150).alpha, 1);
    });

    test('the record button comes back at once', () {
      double at(int time, {int came = 5000}) =>
          RecordButtonFrame.record(back(time, came: came), style).alpha;
      expect(at(0), 0);
      expect(at(75), closeTo(0.5, 1e-9));
      expect(at(150), 1);
      expect(at(0, came: 0), 1);
    });
  });

  test('each platform has its preset', () {
    expect(ChatRecordStyle.of(SoundPlatform.android), ChatRecordStyle.android);
    expect(ChatRecordStyle.of(SoundPlatform.ios), ChatRecordStyle.ios);
    expect(ChatRecordStyle.of(SoundPlatform.desktop), ChatRecordStyle.desktop);
    expect(ChatRecordStyle.of(SoundPlatform.web), ChatRecordStyle.web);
    expect(ChatRecordStyle.web.lock, isNull);
    expect(style.copyWith(), style);
    expect(style.copyWith(withoutLock: true).lock, isNull);
    expect(
      style.copyWith(circle: style.circle.copyWith(radius: 30)),
      isNot(style),
    );
    expect(style.lock!.copyWith(), style.lock);
    expect(style.row.copyWith(), style.row);
    expect(style.motion.copyWith(), style.motion);
  });

  group('the time', () {
    for (final (time, android, ios) in [
      (Duration.zero, '0:00,0', '0:00,00'),
      (const Duration(milliseconds: 9990), '0:09,9', '0:09,99'),
      (const Duration(seconds: 61, milliseconds: 50), '1:01,0', '1:01,05'),
      (const Duration(hours: 1, minutes: 2), '1:02:00,0', '1:02:00,00'),
    ]) {
      test('$time', () {
        expect(const RecordTimeFormat().format(time), android);
        expect(ChatRecordStyle.ios.row.timeFormat.format(time), ios);
      });
    }
  });
}
