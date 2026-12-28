/// Where a floating picture is on its way in and out, by hand from the sizes.
library;

import 'package:chat_ui/src/floating/skin/floating_media_passage.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _window = Size(400, 800);

void main() {
  const scene = FloatingMediaScene(
    box: Rect.fromLTWH(258, 100, 126, 126),
    window: _window,
    room: 3,
    row: Rect.fromLTWH(100, 500, 240, 240),
  );

  test('it grows in its place', () {
    const grow = FloatingMediaPassage$Grow();
    expect(
      grow.frameAt(0, scene),
      const FloatingMediaFrame(scale: .1, opacity: 0),
    );
    expect(grow.frameAt(.5, scene).scale, moreOrLessEquals(.55));
    expect(grow.frameAt(.5, scene).opacity, .5);
    expect(grow.frameAt(1, scene), const FloatingMediaFrame());
  });

  test('it slides in from past the nearer side', () {
    const slide = FloatingMediaPassage$Slide(past: 4);
    expect(
      slide.frameAt(0, scene),
      const FloatingMediaFrame(shift: Offset(400 + 4 - 258, 0)),
    );
    expect(slide.frameAt(.5, scene).shift.dx, 73);
    expect(slide.frameAt(1, scene), const FloatingMediaFrame());
    const left = FloatingMediaScene(
      box: Rect.fromLTWH(4, 4, 150, 150),
      window: _window,
    );
    expect(slide.frameAt(0, left).shift, const Offset(-158, 0));
  });

  test('or from past the nearest of all edges, fading', () {
    const slide = FloatingMediaPassage$Slide(sidesOnly: false, fades: true);
    FloatingMediaFrame from(Rect box) =>
        slide.frameAt(.5, FloatingMediaScene(box: box, window: _window));
    expect(
      from(const Rect.fromLTWH(200, 10, 100, 100)),
      const FloatingMediaFrame(shift: Offset(0, -55), opacity: .25),
    );
    expect(
      from(const Rect.fromLTWH(200, 690, 100, 100)).shift,
      const Offset(0, 55),
    );
    expect(
      from(const Rect.fromLTWH(290, 300, 100, 100)).shift,
      const Offset(55, 0),
    );
  });

  test('V-42: in flight it leaves the row where its picture is, as large, and '
      'is never see-through', () {
    const flight = FloatingMediaPassage$Flight();
    final start = flight.frameAt(0, scene);
    expect(start.scale, 2);
    expect(scene.box.center + start.shift, scene.row!.center);
    final half = flight.frameAt(.5, scene);
    expect(half.scale, 1.5);
    expect(half.opacity, 1);
    expect(half.shift, start.shift / 2);
    expect(flight.frameAt(1, scene), const FloatingMediaFrame());
  });

  test('without a row it comes as it is told to otherwise', () {
    const alone = FloatingMediaScene(
      box: Rect.fromLTWH(258, 100, 126, 126),
      window: _window,
    );
    expect(
      const FloatingMediaPassage$Flight().frameAt(0, alone),
      const FloatingMediaFrame(scale: .1, opacity: 0),
    );
  });
}
