/// Where every part of a round video's picture is, by the time: the tables of
/// the pure frame functions.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

Duration ms(int value) => Duration(milliseconds: value);

void main() {
  final spec = ChatRecordStyle.android.round;
  // A phone 384 wide whose composer begins at 731.
  final place = RecordRoundPlace.of(spec, const Size(384, 832), covered: 101);
  final there = ms(5000);

  RecordRoundFrame at(RecordRoundMoment moment, [RecordRoundSpec? own]) =>
      RecordRoundFrame.at(moment, own ?? spec, place);

  group('the place', () {
    test('of a phone is as wide as the screen but for a margin', () {
      expect(place.picture.width, 356);
      expect(place.picture.height, 356);
      expect(place.picture.center, const Offset(192, 363.5));
    });

    test('in a low window is a share of the shorter side', () {
      final low = RecordRoundPlace.of(spec, const Size(800, 400), covered: 96);
      expect(low.picture.width, closeTo(180, 1e-9));
      expect(low.picture.center, const Offset(400, 150));
    });

    test('is never larger than the look says', () {
      final wide = RecordRoundPlace.of(
        ChatRecordStyle.desktop.round,
        const Size(1200, 900),
      );
      expect(wide.picture.width, 300);
    });

    test('of nothing is nothing', () {
      final none = RecordRoundPlace.of(spec, Size.zero, covered: 100);
      expect(none.picture.width, 0);
    });

    test('of the camera buttons is over the composer, at the start', () {
      final pill = place.cameraButtons(spec.camera!, TextDirection.ltr);
      expect(pill.first, const Rect.fromLTWH(7, 678, 44, 44));
      expect(pill.last, const Rect.fromLTWH(51, 678, 44, 44));
      final mirrored = place.cameraButtons(spec.camera!, TextDirection.rtl);
      expect(mirrored.first, const Rect.fromLTWH(333, 678, 44, 44));
      expect(mirrored.last, const Rect.fromLTWH(289, 678, 44, 44));
    });
  });

  group('coming in', () {
    for (final (time, alpha, scale, down) in [
      (0, 0.0, 0.1, 416.0),
      (45, 0.4375, 0.49375, 234.0),
      (90, 0.75, 0.775, 104.0),
      (135, 0.9375, 0.94375, 26.0),
      (180, 1.0, 1.0, 0.0),
      (900, 1.0, 1.0, 0.0),
    ]) {
      test('at $time ms', () {
        final frame = at(RecordRoundMoment(age: ms(time)));
        expect(frame.alpha, closeTo(alpha, 1e-6));
        expect(frame.picture.width, closeTo(356 * scale, 1e-6));
        expect(frame.picture.center.dx, closeTo(192, 1e-6));
        expect(frame.picture.center.dy, closeTo(363.5 + down, 1e-6));
        expect(frame.buttons, closeTo(alpha, 1e-6));
      });
    }

    test('the chat goes dark over a longer time', () {
      double veil(int time) => at(RecordRoundMoment(age: ms(time))).veil;
      expect(veil(0), 0);
      expect(veil(180), closeTo(0.89, 0.02));
      expect(veil(260), greaterThan(veil(180)));
      expect(veil(520), 1);
    });
  });

  group('the ring', () {
    for (final (time, share) in [
      (0, 0.0),
      (15000, 0.25),
      (30000, 0.5),
      (59500, 0.991666),
      (60000, 1.0),
      (90000, 1.0),
    ]) {
      test('after $time ms', () {
        final frame = at(
          RecordRoundMoment(
            age: there,
            elapsed: ms(time),
            longest: const Duration(minutes: 1),
          ),
        );
        expect(frame.sweep, closeTo(share, 1e-5));
      });
    }

    test('is outside the picture and grows with it', () {
      expect(at(RecordRoundMoment(age: there)).ringRadius(spec), 185.5);
      expect(
        at(const RecordRoundMoment()).ringRadius(spec),
        closeTo(18.55, 1e-6),
      );
    });
  });

  group('the cover', () {
    test('is there until the camera is, and then fades', () {
      double cover(Duration? since) =>
          at(RecordRoundMoment(age: there, seenFor: since)).cover;
      expect(cover(null), 1);
      expect(cover(ms(0)), 1);
      expect(cover(ms(60)), closeTo(0.25, 1e-6));
      expect(cover(ms(120)), 0);
    });

    test('has a light running over it that rests between two runs', () {
      double? light(int clock) =>
          at(RecordRoundMoment(age: there, clock: ms(clock))).sheen;
      expect(light(0), -160);
      expect(light(600), closeTo((356 + 320) / 2 - 160, 1e-6));
      expect(light(1200), isNull);
      expect(light(1439), isNull);
      expect(light(1440), closeTo(-160, 1e-6));
    });

    test('has no light once something was recorded', () {
      final frame = at(
        RecordRoundMoment(age: there, elapsed: ms(100), clock: ms(600)),
      );
      expect(frame.cover, 1);
      expect(frame.sheen, isNull);
    });
  });

  group('the camera changes', () {
    test('and the picture turns around its middle, the ring does not', () {
      double turn(int time) =>
          at(RecordRoundMoment(age: there, flippedFor: ms(time))).turn;
      expect(turn(0), 0);
      expect(turn(40), inExclusiveRange(0, 90));
      // Past the edge it comes from the other side.
      expect(turn(200), inExclusiveRange(-90, 0));
      expect(turn(580), 0);
      final frame = at(RecordRoundMoment(age: there, flippedFor: ms(200)));
      expect(frame.picture, place.picture);
    });

    test('without a turn where the look has none', () {
      final frame = RecordRoundFrame.at(
        RecordRoundMoment(age: there, flippedFor: ms(100)),
        ChatRecordStyle.ios.round,
        place,
      );
      expect(frame.turn, 0);
    });
  });

  group('cancelled', () {
    RecordRoundFrame left(int time, {Duration? age, Duration? elapsed}) => at(
      RecordRoundMoment(
        age: age ?? there,
        elapsed: elapsed ?? there,
        leaving: RecordLeaving.cancelled,
        leftFor: ms(time),
      ),
    );

    test('it goes down to the bin', () {
      expect(left(0).picture, place.picture);
      final half = left(90);
      expect(half.alpha, closeTo(0.25, 1e-6));
      expect(half.picture.width, closeTo(356 * 0.325, 1e-6));
      expect(half.picture.center.dx, closeTo(192 - 168 * 0.75, 1e-6));
      expect(half.picture.center.dy, closeTo(363.5 + 416 * 0.75, 1e-6));
      expect(left(180).alpha, 0);
    });

    test('TB-09 straight down while hardly anything was recorded, however '
        'long it was there', () {
      double middle(int elapsed) =>
          left(90, elapsed: ms(elapsed)).picture.center.dx;
      expect(middle(0), closeTo(192, 1e-6));
      expect(middle(300), closeTo(192, 1e-6));
      expect(middle(301), lessThan(120));
    });

    test('TB-04 on its way in it turns back from where it is', () {
      final came = at(RecordRoundMoment(age: ms(90)));
      final turned = left(0, age: ms(90), elapsed: Duration.zero);
      expect(turned.picture, came.picture);
      expect(turned.veil, came.veil);
      // From 0.775 of its size and 104 below its place, 5/9 of the way out.
      final later = left(60, age: ms(150), elapsed: Duration.zero);
      expect(later.picture.width, closeTo(356 * 0.4, 0.01));
      expect(later.picture.center.dy, closeTo(363.5 + 104 + 312 * 5 / 9, 0.01));
      expect(later.alpha, closeTo(0.75 * 4 / 9, 1e-4));
      expect(later.buttons, later.alpha);
      expect(later.veil, lessThan(came.veil));
      final last = left(179, age: ms(269), elapsed: Duration.zero);
      expect(last.picture.width, closeTo(35.6, 1));
      expect(last.picture.center.dy, closeTo(363.5 + 416, 1));
    });

    test('and the chat comes back', () {
      expect(left(0).veil, 1);
      expect(left(180).veil, closeTo(0.11, 0.02));
      expect(left(520).veil, 0);
    });
  });

  group('sent', () {
    const row = Rect.fromLTWH(156, 480, 220, 220);
    RecordRoundFrame sent(int left, {int? landing, Rect? target = row}) => at(
      RecordRoundMoment(
        age: there,
        elapsed: ms(13000),
        leaving: RecordLeaving.sent,
        leftFor: ms(left),
        waitedFor: ms(left),
        landingFor: landing == null ? null : ms(landing),
        target: target,
      ),
    );

    test('it stays where it is until its row is there', () {
      final frame = sent(400);
      expect(frame.picture, place.picture);
      expect(frame.alpha, 1);
      expect(frame.ring, 1);
      expect(frame.veil, lessThan(0.05));
    });

    test('it flies into its row, up and down faster than along', () {
      expect(sent(100, landing: 0).picture, place.picture);
      final near = sent(200, landing: 100);
      double share(double from, double to, double now) =>
          (now - from) / (to - from);
      final down = share(place.picture.top, row.top, near.picture.top);
      final along = share(place.picture.left, row.left, near.picture.left);
      expect(down, greaterThan(0.75));
      expect(along, lessThan(down));
      expect(
        share(place.picture.width, row.width, near.picture.width),
        closeTo(down, 1e-9),
      );
      final landed = sent(400, landing: 300).picture;
      expect(landed.left, closeTo(row.left, 1e-6));
      expect(landed.top, closeTo(row.top, 1e-6));
      expect(landed.width, closeTo(row.width, 1e-6));
    });

    test('its ring and buttons go, the picture of the row comes', () {
      final near = sent(200, landing: 125);
      expect(near.ring, closeTo(1 - near.flight, 1e-9));
      expect(near.buttons, closeTo(1 - near.flight, 1e-9));
      expect(near.arrival, closeTo(0.5, 1e-9));
      expect(sent(400, landing: 250).arrival, 1);
    });

    test('then it fades off its row', () {
      expect(sent(400, landing: 300).alpha, 1);
      expect(sent(450, landing: 350).alpha, closeTo(0.25, 1e-6));
      expect(sent(500, landing: 400).alpha, 0);
      expect(sent(520, landing: 400).isOver, isTrue);
    });

    test('without a row it gives up and shrinks away', () {
      expect(sent(3000).alpha, 1);
      final going = sent(3150);
      expect(going.alpha, closeTo(0.5, 1e-6));
      expect(going.picture.width, closeTo(356 * 0.75, 1e-6));
      expect(going.isOver, isFalse);
      expect(sent(3300).isOver, isTrue);
    });

    test('nobody waits for a row before the take was handed over', () {
      final frame = at(
        RecordRoundMoment(
          age: there,
          leaving: RecordLeaving.sent,
          leftFor: ms(9000),
        ),
      );
      expect(frame.alpha, 1);
      expect(frame.isOver, isFalse);
    });

    test('a look without a flight lets it fade', () {
      final look = ChatRecordStyle.desktop.round;
      RecordRoundFrame fade(int time) => RecordRoundFrame.at(
        RecordRoundMoment(
          age: there,
          leaving: RecordLeaving.sent,
          leftFor: ms(time),
        ),
        look,
        place,
      );
      expect(fade(0).alpha, 1);
      expect(fade(150).alpha, 0);
      expect(fade(150).isOver, isTrue);
    });
  });

  group('the screen as a light', () {
    const screen = Size(384, 832);

    // How bright the screen is at a place, of all its layers.
    double bright(RecordRoundSpec look, double light, Offset place) {
      final layer = RecordLightFrame.at(
        light,
        look.light,
        screen: screen,
        circle: RecordRoundPlace.of(look, screen, covered: 101).picture,
      ).brightnessAt(place);
      final layers = (look.light.isUnder ? 1 : 0) + (look.light.isOver ? 1 : 0);
      return layers == 2 ? 1 - (1 - layer) * (1 - layer) : layer;
    }

    for (final (platform, light, middle, edge, corner) in [
      // Around the circle nearly white, in its middle nothing.
      (SoundPlatform.android, 1.0, 0.0, 0.89, 1.0),
      (SoundPlatform.android, 0.5, 0.0, 0.0, 0.75),
      (SoundPlatform.android, 0.0, 0.0, 0.0, 0.0),
      // One layer, over the picture too.
      (SoundPlatform.ios, 1.0, 0.25, 0.8, 1.0),
      (SoundPlatform.ios, 0.5, 0.125, 0.4, 0.5),
      (SoundPlatform.ios, 0.0, 0.0, 0.0, 0.0),
    ]) {
      test('${platform.name}, $light on', () {
        final look = ChatRecordStyle.of(platform).round;
        final layer = RecordLightFrame.at(
          light,
          look.light,
          screen: screen,
          circle: RecordRoundPlace.of(look, screen, covered: 101).picture,
        );
        expect(bright(look, light, layer.centre), closeTo(middle, 0.001));
        expect(
          bright(look, light, layer.centre + const Offset(0, 192)),
          closeTo(edge, 0.02),
        );
        expect(bright(look, light, const Offset(0, 831)), corner);
      });
    }

    test(
      'has its middle a little over that of the screen, or in the circle',
      () {
        Offset centre(RecordRoundSpec look, Rect circle) => RecordLightFrame.at(
          1,
          look.light,
          screen: screen,
          circle: circle,
        ).centre;
        const circle = Rect.fromLTWH(10, 100, 200, 200);
        expect(
          centre(ChatRecordStyle.android.round, circle),
          const Offset(192, 332.8),
        );
        expect(
          centre(ChatRecordStyle.ios.round, circle),
          const Offset(110, 190),
        );
      },
    );
  });

  test('the light of the screen follows its own time', () {
    expect(at(RecordRoundMoment(age: there, light: 0.5)).light, 0.5);
    expect(
      at(
        RecordRoundMoment(
          age: there,
          light: 1,
          leaving: RecordLeaving.cancelled,
          leftFor: ms(180),
        ),
      ).light,
      0,
    );
  });

  test('every platform comes in whole and leaves nothing behind', () {
    for (final platform in SoundPlatform.values) {
      final look = ChatRecordStyle.of(platform).round;
      final whole = RecordRoundFrame.at(
        RecordRoundMoment(age: there, seenFor: there),
        look,
        place,
      );
      expect(whole.alpha, 1, reason: platform.name);
      expect(whole.picture, place.picture, reason: platform.name);
      expect(whole.cover, 0, reason: platform.name);
      for (final how in [RecordLeaving.sent, RecordLeaving.cancelled]) {
        final gone = RecordRoundFrame.at(
          RecordRoundMoment(
            age: there,
            leaving: how,
            leftFor: ms(10000),
            waitedFor: ms(10000),
          ),
          look,
          place,
        );
        expect(gone.isOver, isTrue, reason: '${platform.name} ${how.name}');
        expect(gone.alpha, 0, reason: '${platform.name} ${how.name}');
      }
    }
  });

  test('a changed number is a changed look', () {
    final own = spec.copyWith(margin: 40);
    expect(own, isNot(spec));
    expect(
      RecordRoundPlace.of(
        own,
        const Size(384, 832),
        covered: 101,
      ).picture.width,
      304,
    );
    final slow = spec.copyWith(
      motion: spec.motion.copyWith(
        enter: const MotionSpec(Duration(seconds: 1), Curves.linear),
      ),
    );
    expect(at(RecordRoundMoment(age: ms(500)), slow).alpha, 0.5);
  });
}
