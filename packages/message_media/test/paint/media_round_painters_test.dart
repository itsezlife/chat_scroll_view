/// What the ring of a round video draws: where its line, its knob and its
/// shade are, playing, paused and over the seam.
///
/// **Seam:** `MediaRoundRingPainter` on a canvas, at motions run to a
/// moment.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/src/paint/media_round_painters.dart';

void main() {
  const size = Size.square(200);

  PaintPatternPredicate oval(Rect rect, {double? stroke}) =>
      (method, arguments) =>
          method == #drawOval &&
          arguments.first == rect &&
          (stroke == null || (arguments.last as Paint).strokeWidth == stroke);

  void Function(Canvas canvas) drawn(
    MediaRoundRingLook look, {
    required bool isPaused,
  }) {
    final motion = MediaRoundMotion.rest.advance(
      const Duration(seconds: 1),
      look: look,
      isActive: true,
      isPaused: isPaused,
      isHeld: false,
      progress: .25,
    );
    return (canvas) => MediaRoundRingPainter(
      motion: ValueNotifier(motion),
      look: look,
    ).paint(canvas, size);
  }

  test('V-42: playing, the arc alone, at its inset', () {
    expect(
      drawn(MediaRoundRingLook.android, isPaused: false),
      paints..arc(
        rect: const Rect.fromLTRB(5.5, 5.5, 194.5, 194.5),
        strokeWidth: 3,
        style: PaintingStyle.stroke,
        strokeCap: StrokeCap.round,
      ),
    );
    expect(
      drawn(MediaRoundRingLook.android, isPaused: false),
      isNot(paints..circle()),
    );
  });

  test(
    'V-42: paused, the shade, the line, the arc, and the knob at its end',
    () {
      const ring = Rect.fromLTRB(21.5, 21.5, 178.5, 178.5);
      expect(
        drawn(MediaRoundRingLook.android, isPaused: true),
        paints
          ..something(oval(Offset.zero & size))
          ..something(oval(ring, stroke: 4.5))
          ..arc(rect: ring, strokeWidth: 4.5)
          ..circle(x: 178.5, y: 100, radius: 8),
      );
    },
  );

  test('a ring of a host\'s own', () {
    const mine = Color(0xFF00FF00);
    expect(
      drawn(
        MediaRoundRingLook.android.copyWith(inset: 10, stroke: 6, color: mine),
        isPaused: false,
      ),
      paints..arc(
        rect: const Rect.fromLTRB(10, 10, 190, 190),
        strokeWidth: 6,
        color: mine,
      ),
    );
  });
}
