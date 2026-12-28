/// Where a floating picture rests, by hand from the sizes.
library;

import 'package:chat_ui/src/floating/floating_media_layout.dart';
import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:chat_ui/src/floating/floating_media_rest.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _phone = FloatingMediaLayout(
  size: Size(400, 800),
  safe: EdgeInsets.only(top: 40, bottom: 20),
);

void main() {
  group('at the sides', () {
    const rest = FloatingMediaSides();
    const box = Size.square(126);

    Rect at(FloatingMediaPlace place, [FloatingMediaLayout on = _phone]) =>
        rest.rectOf(place, box, on);

    test('it comes at the right, under the header', () {
      expect(
        at(rest.firstPlace(box, _phone)),
        const Rect.fromLTWH(400 - 126 - 16, 40 + 56 + 16, 126, 126),
      );
    });

    test('its height is held inside the safe area, whatever was kept', () {
      expect(
        at(const FloatingMediaPlace.side(isRight: true, top: 5000)).bottom,
        800 - 20 - 16,
      );
      expect(
        at(const FloatingMediaPlace.side(isRight: true, top: -90)).top,
        40 + 16,
      );
    });

    test('it goes to the side its middle is nearer to, at its height', () {
      FloatingMediaPlace from(double left, double top) =>
          rest.nearestTo(Offset(left, top) & box, _phone);
      expect(
        from(136, 300),
        const FloatingMediaPlace.side(isRight: false, top: 260),
      );
      expect(
        from(137, 300),
        const FloatingMediaPlace.side(isRight: true, top: 260),
      );
      expect(at(from(137, 790)).bottom, 800 - 20 - 16);
    });

    test('a window too small for it keeps its top edge', () {
      const small = FloatingMediaLayout(size: Size(200, 100));
      expect(at(rest.firstPlace(box, small), small).top, 16);
    });
  });

  group('in the corners of the window', () {
    const rest = FloatingMediaCorners(margin: 4, header: 44, composer: 48);
    const box = Size.square(150);

    Rect at(FloatingMediaPlace place, [FloatingMediaLayout on = _phone]) =>
        rest.rectOf(place, box, on);

    test('it comes at the top right, under the header', () {
      expect(
        at(rest.firstPlace(box, _phone)),
        const Rect.fromLTWH(400 - 150 - 4, 40 + 44 + 4, 150, 150),
      );
    });

    test('its lower corners are over the composer, and over the keyboard', () {
      const place = FloatingMediaPlace.corner(isRight: false, isBottom: true);
      expect(at(place), const Rect.fromLTWH(4, 800 - 20 - 52 - 150, 150, 150));
      expect(
        at(
          place,
          const FloatingMediaLayout(size: Size(400, 800), keyboard: 300),
        ).bottom,
        800 - 300 - 52,
      );
    });

    test('it goes to the corner of the quarter its middle is in', () {
      expect(
        rest.nearestTo(const Offset(130, 340) & box, _phone),
        const FloatingMediaPlace.corner(isRight: true, isBottom: true),
      );
      expect(
        rest.nearestTo(const Offset(120, 320) & box, _phone),
        const FloatingMediaPlace.corner(isRight: false, isBottom: false),
      );
    });
  });

  group('in the corners of the areas its screens report', () {
    const rest = FloatingMediaCorners(usesAreas: true);
    const box = Size.square(152);
    const chat = FloatingMediaArea(
      id: 'chat',
      rect: Rect.fromLTRB(300, 50, 900, 550),
      isMain: true,
    );
    const info = FloatingMediaArea(
      id: 'info',
      rect: Rect.fromLTRB(900, 50, 1250, 600),
    );
    const both = FloatingMediaLayout(
      size: Size(1250, 600),
      areas: [info, chat],
    );

    test('it comes at the top right of the main one', () {
      final place = rest.firstPlace(box, both);
      expect(
        place,
        const FloatingMediaPlace.corner(
          isRight: true,
          isBottom: false,
          area: 'chat',
        ),
      );
      expect(
        rest.rectOf(place, box, both),
        const Rect.fromLTWH(900 - 152, 50, 152, 152),
      );
    });

    test('it goes to the nearest corner of any of them, and stays that '
        "area's", () {
      final place = rest.nearestTo(const Offset(1000, 400) & box, both);
      expect(
        place,
        const FloatingMediaPlace.corner(
          isRight: true,
          isBottom: true,
          area: 'info',
        ),
      );
      expect(rest.rectOf(place, box, both).bottomRight, info.rect.bottomRight);
    });

    test('without its own it is in the main one, and without any in the '
        'window', () {
      const place = FloatingMediaPlace.corner(
        isRight: true,
        isBottom: true,
        area: 'info',
      );
      expect(
        rest
            .rectOf(
              place,
              box,
              const FloatingMediaLayout(size: Size(900, 600), areas: [chat]),
            )
            .bottomRight,
        chat.rect.bottomRight,
      );
      expect(
        rest
            .rectOf(place, box, const FloatingMediaLayout(size: Size(900, 600)))
            .bottomRight,
        const Offset(900, 600),
      );
    });
  });
}
