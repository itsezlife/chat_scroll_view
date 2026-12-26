/// The frames of a floating picture under and after the finger, by hand from
/// the values.
library;

import 'dart:math' as math;

import 'package:chat_ui/src/floating/skin/floating_media_drag_motion.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show MotionSpec;
import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _window = Size(400, 800);

Rect _at(double left, [double top = 300]) => Rect.fromLTWH(left, top, 120, 120);

void main() {
  test('past a side it fades to a half at half its width, and no further', () {
    const fade = FloatingMediaFade$Sides();
    double of(double left) => fade.opacityOf(_at(left), _window);
    expect(of(0), 1);
    expect(of(-30), .75);
    expect(of(-60), .5);
    expect(of(-119), .5);
    expect(of(280 + 30), .75);
    expect(fade.opacityOf(_at(100, -90), _window), 1);
  });

  test('or it is as opaque as what is inside', () {
    const fade = FloatingMediaFade$Inside();
    expect(fade.opacityOf(_at(100), _window), 1);
    expect(fade.opacityOf(_at(-30, -60), _window), .5);
    expect(fade.opacityOf(_at(100, 770), _window), .25);
    expect(fade.opacityOf(_at(900), _window), 0);
  });

  group('on a spring', () {
    const spring = FloatingMediaSettle$Spring();
    Offset? at(int ms, {Offset velocity = Offset.zero}) => spring.at(
      Duration(milliseconds: ms),
      const Offset(100, 300),
      const Offset(200, 300),
      velocity,
    );

    test('it follows the equation of a spring of 650 and .75', () {
      final w = math.sqrt(650);
      final wd = w * math.sqrt(1 - .75 * .75);
      for (final ms in [40, 100, 160]) {
        final t = ms / 1000;
        final left =
            math.exp(-.75 * w * t) *
            (math.cos(wd * t) + .75 * w / wd * math.sin(wd * t));
        expect(at(ms)!.dx, moreOrLessEquals(200 - 100 * left, epsilon: .01));
      }
    });

    test('it swings past by three hundredths, and stops', () {
      final xs = [for (var ms = 0; ms < 400; ms += 4) at(ms)?.dx ?? 200];
      expect(xs.reduce(math.max), moreOrLessEquals(202.8, epsilon: .1));
      expect(at(1500), isNull);
    });

    test("the finger's speed goes on", () {
      final slow = at(16)!.dx;
      expect(
        at(16, velocity: const Offset(2000, 0))!.dx,
        greaterThan(slow + 15),
      );
      expect(at(16, velocity: const Offset(0, 1000))!.dy, greaterThan(310));
    });
  });

  test('in a set time it is there when the time is over', () {
    const settle = FloatingMediaSettle$Timed(
      MotionSpec(Duration(milliseconds: 200), Curves.linear),
    );
    Offset? at(int ms) => settle.at(
      Duration(milliseconds: ms),
      Offset.zero,
      const Offset(100, 50),
      const Offset(9000, 0),
    );
    expect(at(100), const Offset(50, 25));
    expect(at(200), isNull);
  });

  test('thrown out it ends just past its edge, at its height or that of its '
      'place', () {
    const out = FloatingMediaThrow(
      spec: MotionSpec(Duration(milliseconds: 150), Curves.linear),
      past: 4,
    );
    Offset end(AxisDirection edge, [FloatingMediaThrow by = out]) =>
        by.endOf(_at(-20), edge, _window, const Offset(4, 90));
    expect(end(AxisDirection.left), const Offset(-124, 300));
    expect(end(AxisDirection.right), const Offset(404, 300));
    expect(end(AxisDirection.up), const Offset(-20, -124));
    expect(end(AxisDirection.down), const Offset(-20, 804));
    expect(
      end(
        AxisDirection.left,
        FloatingMediaThrow(spec: out.spec, past: 4, fromRest: true),
      ),
      const Offset(-124, 90),
    );
  });
}
