/// The frames of a phone's reaction strip under a pull.
///
/// **Seam:** [ChatMessageMenuStripFrame.of], a pure function of the measures
/// and the pull.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final layout = ChatMessageMenuStripLayout.sheet.expanding;
  ChatMessageMenuStripFrame at(double pull, {bool hasNext = true}) =>
      ChatMessageMenuStripFrame.of(
        layout,
        shown: 7,
        pull: pull,
        hasNext: hasNext,
      );

  test('at rest: seven slots of 36 and the control, 8 in at either end', () {
    final frame = at(0);
    expect(frame.size, const Size(304, 48));
    expect(frame.surface, const Rect.fromLTWH(0, 0, 304, 48));
    expect(frame.radius, 24);
    expect(
      [for (final slot in frame.slots) slot.left],
      [8, 44, 80, 116, 152, 188, 224],
    );
    expect(frame.next, isNull);
    expect(frame.control, const Rect.fromLTWH(260, 0, 36, 48));
    expect(frame.disc, const Rect.fromLTWH(263, 9, 30, 30));
  });

  // Worked by hand: a slot from x goes x / 286 of 46 a pull; the next one
  // comes from 258 less 8 and goes 258 / 284 of 34.
  for (final (:pull, :first, :last, :next, :scale, :grown)
      in <
        ({
          double pull,
          double first,
          double last,
          double next,
          double scale,
          double grown,
        })
      >[
        (
          pull: 0.25,
          first: 7.68,
          last: 214.99,
          next: 242.28,
          scale: 0.25,
          grown: 1.5,
        ),
        (
          pull: 0.5,
          first: 7.36,
          last: 205.99,
          next: 234.56,
          scale: 0.5,
          grown: 3,
        ),
        (
          pull: 0.95,
          first: 6.78,
          last: 189.77,
          next: 220.66,
          scale: 0.95,
          grown: 5.7,
        ),
        (
          pull: 1.0,
          first: 6.71,
          last: 187.97,
          next: 219.11,
          scale: 1.0,
          grown: 6,
        ),
        (
          pull: 2.0,
          first: 5.43,
          last: 151.94,
          next: 188.23,
          scale: 1.0,
          grown: 12,
        ),
      ]) {
    test('pulled to $pull', () {
      final frame = at(pull);
      expect(frame.slots.first.left, closeTo(first, 0.01));
      expect(frame.slots.last.left, closeTo(last, 0.01));
      expect(frame.next!.left, closeTo(next, 0.01));
      expect(frame.nextScale, scale);
      expect(
        frame.surface,
        rectMoreOrLessEquals(Rect.fromLTRB(0, -grown, 304, 48 + grown)),
      );
      expect(frame.radius, 24);
      expect(frame.control.left, 260);
      expect(frame.disc.width, 30);
      expect(frame.disc.height, closeTo(30 + 2 * grown, 1e-9));
      expect(frame.iconShift, closeTo(grown, 1e-9));

      final pitches = [
        for (var i = 1; i < 7; i++)
          frame.slots[i].left - frame.slots[i - 1].left,
      ];
      for (final pitch in pitches) {
        expect(pitch, closeTo(pitches.first, 1e-9), reason: 'an even pitch');
      }
      for (final slot in [...frame.slots, frame.next!, frame.control]) {
        expect(slot.width, closeTo(36, 1e-9), reason: 'nothing is squeezed');
        expect(slot.height, 48);
        expect(slot.center.dy, 24, reason: 'one line');
      }
    });
  }

  test('with nothing left to bring out the slots still make room', () {
    final frame = at(1, hasNext: false);
    expect(frame.next, isNull);
    expect(frame.slots.last.left, closeTo(187.97, 0.01));
  });

  test('right to left it is the same from the other end', () {
    final ltr = at(0.5);
    final rtl = ltr.mirrored;
    expect(rtl.slots.first.right, closeTo(304 - ltr.slots.first.left, 1e-9));
    expect(rtl.control.right, 304 - 260);
    expect(rtl.surface, ltr.surface);
  });
}
