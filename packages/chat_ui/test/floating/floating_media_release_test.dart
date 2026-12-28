/// What a drag's end does with a floating picture, on each side of every
/// limit.
library;

import 'package:chat_ui/src/floating/floating_media_layout.dart';
import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:chat_ui/src/floating/floating_media_release.dart';
import 'package:chat_ui/src/floating/floating_media_rest.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _window = FloatingMediaLayout(size: Size(400, 800));

void main() {
  group('by the sides', () {
    FloatingMediaLetGo letGo(
      double left, {
      double top = 300,
      Offset speed = Offset.zero,
    }) => const FloatingMediaRelease$Sides().letGo(
      Rect.fromLTWH(left, top, 120, 120),
      speed,
      _window,
      const FloatingMediaSides(),
    );
    const left = FloatingMediaLetGo.goes(AxisDirection.left);
    const right = FloatingMediaLetGo.goes(AxisDirection.right);
    FloatingMediaLetGo rests({required bool isRight, double top = 300}) =>
        FloatingMediaLetGo.rests(
          FloatingMediaPlace.side(isRight: isRight, top: top),
        );

    test('a quarter of it past an edge stays, more leaves', () {
      expect(letGo(-30), rests(isRight: false));
      expect(letGo(-31), left);
      expect(letGo(310), rests(isRight: true));
      expect(letGo(311), right);
    });

    test('past an edge at all it leaves when it is thrown that way', () {
      expect(letGo(-1, speed: const Offset(-801, 0)), left);
      expect(letGo(-1, speed: const Offset(-800, 0)), rests(isRight: false));
      expect(letGo(0, speed: const Offset(-801, 0)), rests(isRight: false));
      expect(letGo(281, speed: const Offset(801, 0)), right);
      expect(letGo(281, speed: const Offset(-801, 0)), rests(isRight: true));
    });

    test('it runs on with the finger: across, and up or down', () {
      expect(letGo(16, speed: const Offset(868, 0)), rests(isRight: true));
      expect(letGo(16, speed: const Offset(860, 0)), rests(isRight: false));
      expect(
        letGo(16, speed: const Offset(0, 1000)),
        rests(isRight: false, top: 400),
      );
    });
  });

  group('by the angle', () {
    // The middle of the box is in the quarter the name tells.
    FloatingMediaLetGo from(
      ({bool isRight, bool isBottom}) quarter,
      double degrees, {
      double speed = 500,
    }) => const FloatingMediaRelease$Angle().letGo(
      Rect.fromLTWH(
        quarter.isRight ? 200 : 50,
        quarter.isBottom ? 500 : 100,
        150,
        150,
      ),
      Offset.fromDirection(-degrees * 3.141592653589793 / 180, speed),
      _window,
      const FloatingMediaCorners(),
    );

    String of(FloatingMediaLetGo go) => switch (go) {
      FloatingMediaLetGo$Rests(
        place: FloatingMediaPlace$Corner(:final isRight, :final isBottom),
      ) =>
        '${isBottom ? 'bottom' : 'top'} ${isRight ? 'right' : 'left'}',
      FloatingMediaLetGo$Goes(:final edge) => 'out ${edge.name}',
      _ => '$go',
    };

    test('slower than a fling it goes to its own quarter', () {
      const quarter = (isRight: false, isBottom: false);
      expect(of(from(quarter, 180, speed: 499)), 'top left');
      expect(of(from(quarter, 180, speed: 501)), 'out left');
    });

    test('a fling goes where it points, and out where there is nothing', () {
      const table = {
        (isRight: false, isBottom: false): {
          1: 'top right',
          59: 'top right',
          90: 'out left',
          180: 'out left',
          211: 'bottom left',
          270: 'bottom left',
          315: 'bottom right',
          331: 'top right',
        },
        (isRight: true, isBottom: false): {
          0: 'out right',
          90: 'out right',
          121: 'top left',
          180: 'top left',
          225: 'bottom left',
          270: 'bottom right',
          329: 'bottom right',
        },
        (isRight: false, isBottom: true): {
          0: 'bottom right',
          45: 'top right',
          90: 'top left',
          149: 'top left',
          180: 'out left',
          270: 'out left',
          301: 'bottom right',
        },
        (isRight: true, isBottom: true): {
          0: 'out right',
          31: 'top right',
          90: 'top right',
          135: 'top left',
          180: 'bottom left',
          239: 'bottom left',
          270: 'out right',
        },
      };
      for (final MapEntry(key: quarter, value: row) in table.entries) {
        for (final MapEntry(key: degrees, value: goes) in row.entries) {
          expect(
            of(from(quarter, degrees.toDouble(), speed: 900)),
            goes,
            reason: '$quarter at $degrees',
          );
        }
      }
    });
  });

  group('by the share inside', () {
    FloatingMediaLetGo letGo(double left, double top) =>
        const FloatingMediaRelease$Inside().letGo(
          Rect.fromLTWH(left, top, 152, 152),
          const Offset(5000, 0),
          _window,
          const FloatingMediaCorners(),
        );

    test('half of it inside stays, less leaves by the edge it is past', () {
      expect(
        letGo(-76, 100),
        const FloatingMediaLetGo.rests(
          FloatingMediaPlace.corner(isRight: false, isBottom: false),
        ),
      );
      expect(
        letGo(-77, 100),
        const FloatingMediaLetGo.goes(AxisDirection.left),
      );
      expect(
        letGo(325, 100),
        const FloatingMediaLetGo.goes(AxisDirection.right),
      );
      expect(letGo(100, -77), const FloatingMediaLetGo.goes(AxisDirection.up));
      expect(
        letGo(100, 725),
        const FloatingMediaLetGo.goes(AxisDirection.down),
      );
    });
  });
}
