/// Where a view-once message, its sparks and its dust are at a moment.
///
/// **Seam:** `ViewOnceFrame`, `ViewOnceDrain`, `ViewOnceSparks`,
/// `ViewOnceDust`: pure functions of the time.
library;

import 'dart:math' as math;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../view_once_rig.dart';

void main() {
  const window = Size(400, 800);
  const viewport = Rect.fromLTRB(0, 80, 400, 740);

  ViewOnceFrame frame(
    double open,
    Rect rect, {
    ViewOnceStyle style = ViewOnceStyle.android,
    bool isRound = false,
    EdgeInsets bars = EdgeInsets.zero,
  }) => ViewOnceFrame.at(
    open,
    anchor: ViewOnceAnchor(rect: rect, viewport: viewport),
    window: window,
    bars: bars,
    style: style,
    isRound: isRound,
  );

  group('frame', () {
    const row = Rect.fromLTWH(10, 600, 250, 60);

    test('at the row it is the row, clipped as the row is', () {
      final it = frame(0, row);
      expect(it.message, row);
      expect(it.clip.top, 80);
      expect(it.clip.bottom, 740);
    });

    test('there, nothing clips it', () {
      final it = frame(1, row);
      expect(it.clip.top, lessThanOrEqualTo(0));
      expect(it.clip.bottom, greaterThanOrEqualTo(800));
    });

    test('Android: a voice goes towards the middle and keeps its side', () {
      // Its middle, 630, is held at 560; 0.78 of the 160 below the middle.
      final it = frame(1, row).message;
      expect(it.center.dy, closeTo(400 + 160 * 0.78, 0.01));
      expect(it.left, 10);
      expect(it.size, row.size);
    });

    test('Android: from the upper end it stays above the middle', () {
      final it = frame(1, const Rect.fromLTWH(10, 100, 250, 60)).message;
      expect(it.center.dy, closeTo(400 - 160 * 0.78, 0.01));
    });

    test('Android: the middle is that of what the system\'s bars leave', () {
      const bars = EdgeInsets.only(top: 30, bottom: 50);
      final voice = frame(1, row, bars: bars).message;
      expect(voice.center.dy, closeTo(400 - 10 + 160 * 0.78, 0.01));
      final round = frame(1, row, bars: bars, isRound: true).message;
      expect(round.center.dy, 390);
      final other = frame(1, row, bars: bars, style: ViewOnceStyle.ios).message;
      expect(other.center.dy, 400);
    });

    test('iOS: a voice goes to the middle and keeps its side', () {
      final it = frame(1, row, style: ViewOnceStyle.ios).message;
      expect(it.center.dy, 400);
      expect(it.left, 10);
    });

    test('desktop: a voice is in the middle both ways', () {
      final it = frame(1, row, style: ViewOnceStyle.desktop).message;
      expect(it.center, const Offset(200, 400));
      expect(it.size, row.size);
    });

    const circle = Rect.fromLTWH(12, 500, 200, 200);
    for (final (name, style, diameter) in [
      ('Android', ViewOnceStyle.android, 360 * 0.92),
      ('iOS', ViewOnceStyle.ios, 398.0),
      ('desktop', ViewOnceStyle.desktop, 200.0),
    ]) {
      test('$name: a round grows to its size in the middle', () {
        final it = frame(1, circle, style: style, isRound: true).message;
        expect(it.width, closeTo(diameter, 0.01));
        expect(it.height, closeTo(diameter, 0.01));
        expect(it.center.dx, closeTo(200, 0.01));
        expect(it.center.dy, closeTo(400, 0.01));
      });
    }

    test('halfway it is halfway', () {
      final it = frame(0.5, circle, isRound: true).message;
      expect(it.width, closeTo((200 + 331.2) / 2, 0.01));
    });
  });

  group('drain', () {
    test('it hurries ahead of the way, and is whole at its end', () {
      const motion = ViewOnceMotion();
      expect(ViewOnceDrain.at(0, motion, back: false), 0);
      expect(ViewOnceDrain.at(0.8, motion, back: false), 1);
      expect(ViewOnceDrain.at(1, motion, back: false), 1);
      expect(
        ViewOnceDrain.at(0.4, motion, back: false),
        closeTo(Curves.easeOut.transform(0.5), 1e-9),
      );
      expect(
        ViewOnceDrain.at(0.4, motion, back: true),
        closeTo(Curves.easeIn.transform(0.5), 1e-9),
      );
    });
  });

  group('sparks', () {
    const step = Duration(microseconds: 16667);
    const look = ViewOnceSparkLook(
      most: 10,
      perStep: 4,
      speed: (min: 60, max: 60),
      life: (min: 0.5, max: 0.5),
      spread: (from: 0, to: 0),
    );

    test('so many start in a step, and no more than the most', () {
      final sparks = ViewOnceSparks(look, random: math.Random(1))
        ..advance(step, from: Rect.zero);
      expect(sparks.length, 4);
      sparks
        ..advance(step, from: Rect.zero)
        ..advance(step, from: Rect.zero)
        ..advance(step, from: Rect.zero);
      expect(sparks.length, 10);
    });

    test('as many start in a second whatever the frame rate', () {
      const sparse = ViewOnceSparkLook(
        most: 500,
        perStep: 1,
        speed: (min: 1, max: 1),
        life: (min: 9, max: 9),
      );
      final slow = ViewOnceSparks(sparse);
      final fast = ViewOnceSparks(sparse);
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
      const trailing = ViewOnceSparkLook(
        most: 9,
        perStep: 3,
        speed: (min: 0, max: 0),
        life: (min: 9, max: 9),
        trails: true,
      );
      final sparks = ViewOnceSparks(trailing)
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
      const dense = ViewOnceSparkLook(
        most: 500,
        perStep: 1,
        steps: 90,
        speed: (min: 1, max: 1),
        life: (min: 9, max: 9),
      );
      final sparks = ViewOnceSparks(dense);
      for (var i = 0; i < 60; i++) {
        sparks.advance(step, from: Rect.zero);
      }
      expect(sparks.length, closeTo(90, 1));
    });

    test('one flies its way at its speed and goes out', () {
      final sparks = ViewOnceSparks(look, random: math.Random(1))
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
      final sparks = ViewOnceSparks(
        const ViewOnceSparkLook(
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

  test('android\'s sparks go as fast as the pixels of a dense screen say', () {
    // 100 to 120, and 150 to 250 pixels a second, at 2.8125 of them to one.
    final voice = ViewOnceStyle.android.voice.control!.ring.sparks!;
    final round = ViewOnceStyle.android.round.ring.sparks!;
    expect(voice.speed.min, closeTo(100 / 2.8125, 0.05));
    expect(voice.speed.max, closeTo(120 / 2.8125, 0.05));
    expect(round.speed.min, closeTo(150 / 2.8125, 0.05));
    expect(round.speed.max, closeTo(250 / 2.8125, 0.05));
    expect(round.trails, isTrue);
  });

  group('flame', () {
    const look = ViewOnceFlameLook();
    ViewOnceFlameFrame at(int ms) =>
        ViewOnceFlameFrame.at(Duration(milliseconds: ms), look);

    test('swells and shrinks as the look says', () {
      expect(at(300).wide, closeTo(0.9, 1e-3));
      expect(at(300).tall, closeTo(1.1, 1e-3));
      expect(at(584).wide, closeTo(1.18, 1e-3));
      expect(at(584).tall, closeTo(0.83, 1e-3));
      expect(at(442).wide, closeTo(1.04, 0.01));
    });

    test('embers come off it, rise, shrink and are gone', () {
      final ember = look.embers.last;
      expect(at(990).embers, isEmpty);
      expect(at(1000).embers.single, ember.from);
      final half = at(1000 + ember.life.inMilliseconds ~/ 2).embers.single;
      expect(half.top, inExclusiveRange(ember.to.top, ember.from.top));
      expect(half.width, inExclusiveRange(ember.to.width, ember.from.width));
      expect(at(1000 + ember.life.inMilliseconds + 1).embers, isEmpty);
      expect(at(3000).embers.single, ember.from, reason: 'the next loop');
    });

    test('its tongues lick in rounds of their own', () {
      expect(at(0).lick, 0);
      expect(at(125).lick, closeTo(0.25, 1e-6));
      expect(at(625).lick, closeTo(0.25, 1e-6));
    });
  });

  group('dust', () {
    ViewOnceDust dust([Size size = const Size(250, 60)]) =>
        ViewOnceDust(size, const ViewOnceDustLook(), random: math.Random(1));

    test('its squares cover the message, and are not too many', () {
      final small = dust();
      expect(small.length * small.side * small.side, greaterThan(250 * 60 - 1));
      final large = dust(const Size(332, 332));
      expect(large.length, lessThanOrEqualTo(51000));
      expect(large.length * large.side * large.side, greaterThan(332 * 332));
    });

    test('android: a round video\'s squares are as small as a voice\'s', () {
      const look = ViewOnceDustLook();
      expect(ViewOnceDust(const Size(331, 331), look).side, lessThan(1.6));
      expect(ViewOnceDust(const Size(219, 72), look).side, 1.5);
    });

    test('at first it is the message', () {
      final it = dust();
      final home = it.squareAt(0, Duration.zero);
      expect(home.at.dx, closeTo(0, 0.5));
      expect(home.at.dy, closeTo(0, 0.5));
      expect(home.alpha, 1);
    });

    test('the end begins later than the start', () {
      final it = dust();
      const early = Duration(milliseconds: 250);
      final last = (250 / it.side).ceil() - 1;
      Offset moved(int index) =>
          it.squareAt(index, early).at - it.squareAt(index, Duration.zero).at;
      expect(moved(0).distance, greaterThan(1));
      expect(moved(last).distance, 0);
    });

    test('nothing is left at its end', () {
      final it = dust();
      for (var index = 0; index < it.length; index += 7) {
        expect(it.squareAt(index, it.lasts).alpha, 0);
      }
      expect(it.lasts, lessThan(const Duration(milliseconds: 2400)));
    });

    test('it is drawn up', () {
      final it = dust();
      const late = Duration(milliseconds: 900);
      var rise = 0.0;
      for (var index = 0; index < it.length; index++) {
        rise +=
            it.squareAt(index, late).at.dy -
            it.squareAt(index, Duration.zero).at.dy;
      }
      expect(rise / it.length, lessThan(-5));
    });
  });

  group('how a surface goes', () {
    ViewOnceLeave leave(
      ViewOnceEnd end, {
      bool isSpent = false,
      bool hasRow = true,
      ViewOnceStyle style = ViewOnceStyle.android,
    }) => ViewOnceLeave.of(
      ViewOnceState$Leaving(ViewOnceRig.request(), end: end, isSpent: isSpent),
      style,
      hasRow: hasRow,
    );

    test('spent crumbles, not spent goes back to its row', () {
      expect(leave(ViewOnceEnd.closed, isSpent: true), ViewOnceLeave.toDust);
      expect(leave(ViewOnceEnd.closed), ViewOnceLeave.toRow);
      expect(leave(ViewOnceEnd.failed), ViewOnceLeave.toRow);
    });

    test('without its row it fades', () {
      expect(leave(ViewOnceEnd.closed, hasRow: false), ViewOnceLeave.fades);
      expect(leave(ViewOnceEnd.gone), ViewOnceLeave.fades);
    });

    test('a desktop fades both', () {
      for (final isSpent in [true, false]) {
        expect(
          leave(
            ViewOnceEnd.closed,
            isSpent: isSpent,
            style: ViewOnceStyle.desktop,
          ),
          ViewOnceLeave.fades,
        );
      }
    });
  });
}
