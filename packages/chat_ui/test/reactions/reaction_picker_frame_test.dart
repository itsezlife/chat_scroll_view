/// The picker's frames between the strip and the open picker, and the cells'
/// cascade.
///
/// **Seam:** [ReactionPickerFrame] and [ReactionPickerCascade], plain values
/// of the progress and the time. The numbers are worked out by hand for a
/// strip 304 by 48 at (50, 200) and the picker open 300 square at (52, 114.375):
/// the first slot's picture 29 in the middle of (58, 206, 36, 36), its cell's
/// 30.75 round (75.125, 224).
library;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatMessageMenuStripControl,
        ChatMessageMenuStripPull,
        ChatMessageMenuStripSlots;
import 'package:chat_ui/src/reactions/reaction_picker_frame.dart';
import 'package:chat_ui/src/reactions/reaction_picker_layout.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _layout = ReactionPickerLayout$Mobile();
const _strip = Rect.fromLTWH(50, 200, 304, 48);
final _reactions = [
  for (var i = 0; i < 8; i++) Reaction.emoji(String.fromCharCode(0x1F600 + i)),
];
const _unknown = Reaction.emoji('🫥');
const _room = ReactionPickerRoom(
  strip: _strip,
  screen: Size(400, 800),
  padding: EdgeInsets.zero,
  count: 8,
  packs: true,
);

Rect _slot(int index) => Rect.fromLTWH(58.0 + 36 * index, 206, 36, 36);

ChatMessageMenuStripControl _control({required double pull}) =>
    (slot: _slot(7), pull: pull, picture: (_, _) => const SizedBox());

ReactionPickerPath _path({
  Reaction? extra,
  double scroll = 0,
  bool results = false,
}) => ReactionPickerPath(
  layout: _layout,
  room: _room,
  from: ChatMessageMenuStripSlots(
    strip: _strip,
    slots: {
      for (var i = 0; i < 7; i++) _reactions[i]: _slot(i),
      ?extra: _slot(7),
    },
    control: _control(pull: 0),
  ),
  reactions: _reactions,
  chosen: {_reactions[1]},
  scroll: scroll,
  results: results,
);

Matcher _near(double value) => moreOrLessEquals(value, epsilon: 0.01);

void main() {
  test('open, the picker is over the strip, its first row on the line', () {
    final open = _path().open;
    expect(open.size, const Size(300, 300));
    expect(open.left, _strip.left + 2);
    // The tabs (36), the field's row (52), 3.5 and half a row.
    expect(open.top, _near(224 - 36 - 52 - 3.5 - 18.125));
  });

  for (final (p, left, top, right, bottom, radius, alpha)
      in <(double, double, double, double, double, double, double)>[
        (0, 50, 200, 354, 248, 24, 1),
        (0.25, 50.5, 178.59, 353.5, 289.59, 20, 0.75),
        (0.5, 51, 157.19, 353, 331.19, 16, 0.5),
        (0.75, 51.5, 135.78, 352.5, 372.78, 12, 0.25),
        (1, 52, 114.375, 352, 414.375, 8, 0),
      ]) {
    test('at $p the surface, its corners and what goes', () {
      final frame = _path(extra: _unknown).at(p, cascades: true);
      expect(frame.surface.left, _near(left));
      expect(frame.surface.top, _near(top));
      expect(frame.surface.right, _near(right));
      expect(frame.surface.bottom, _near(bottom));
      expect(frame.radius, _near(radius));
      // The control: fades and shrinks, and keeps to the end of the surface.
      final control = frame.control!;
      expect(control.alpha, _near(alpha));
      expect(control.scale, _near(alpha));
      expect(control.rect.left, _near(_slot(7).left + right - 354));
      expect(control.rect.top, 206);
      // A picture with no cell goes with the surface's corner and fades.
      final (rect: gone, alpha: goneAlpha, mark: _, markRadius: _) =
          frame.pictures[_unknown]!;
      expect(gone.center.dx, _near(_slot(7).center.dx + left - 50));
      expect(gone.center.dy, _near(224 + top - 200));
      expect(goneAlpha, _near(alpha));
    });
  }

  for (final (p, x, side, scale) in <(double, double, double, double)>[
    (0, 76, 29, 0.9431),
    (0.25, 75.78, 29.4375, 0.9573),
    (0.5, 75.56, 29.875, 0.9715),
    (0.75, 75.34, 30.3125, 0.9858),
    (1, 75.125, 30.75, 1),
  ]) {
    test('at $p a picture is on its way to its cell, and the page with it', () {
      final frame = _path().at(p, cascades: true);
      final picture = frame.pictures[_reactions.first]!;
      expect(picture.rect.center.dx, _near(x));
      expect(picture.rect.center.dy, _near(224));
      expect(picture.rect.width, _near(side));
      expect(picture.alpha, 1);
      expect(picture.mark, isNull);
      expect(frame.pageScale, _near(scale));
      expect(frame.pageAlpha, 1);
      // A page whose cells cascade comes down only, not across.
      expect(frame.pageOffset.dx, 0);

      final fading = _path().at(p, cascades: false);
      expect(fading.pageAlpha, p);
      // The picture's cell is where the picture is.
      const cell = Offset(75.125 - 30.75 / 2, 224 - 30.75 / 2);
      expect(fading.pagePivot.dx, _near(cell.dx));
      expect(
        (cell + fading.pageOffset - picture.rect.topLeft).distance,
        lessThan(.01),
      );
    });
  }

  test("the user's own keeps its mark: a disc that squares to the cell", () {
    final at0 = _path().at(0, cascades: true).pictures[_reactions[1]]!;
    expect(at0.mark!.width, _near(34));
    expect(at0.markRadius, _near(17));
    final half = _path().at(0.5, cascades: true).pictures[_reactions[1]]!;
    // Half way between 34 and 34.25 over the scale, times the scale.
    expect(half.mark!.width, _near(34.64));
    final at1 = _path().at(1, cascades: true).pictures[_reactions[1]]!;
    expect(at1.mark!.width, _near(34.25));
    expect(at1.markRadius, _near(4 * 30.75 / 29));
  });

  // Scrolled by 120 the first row ends at 122.125, over the grid's top at
  // 150.375.
  for (final (p, top) in <(double, double)>[
    (0, 200),
    (0.25, 178.594),
    (0.5, 157.1875),
    (0.75, 135.781),
    (1, 114.375),
  ]) {
    test('at $p a page scrolled past the first row stays where it is and '
        'fades, the pictures come in on the surface', () {
      final frame = _path(scroll: 120).at(p, cascades: false);
      expect(frame.surface.top, _near(top));
      expect(frame.pageOffset, Offset.zero);
      expect(frame.pageScale, 1);
      expect(frame.pageAlpha, p);
      expect(frame.picturesTop, _near(top + 36 * p));
      for (var i = 0; i < 7; i++) {
        final (:rect, :alpha, :mark, markRadius: _) =
            frame.pictures[_reactions[i]]!;
        expect(alpha, _near(1 - p));
        expect(rect.center.dx, _near(76 + 36 * i + 2 * p));
        expect(rect.center.dy, _near(24 + top));
        // The user's own has its disc all the way: the strip's has one.
        expect(mark?.center, i == 1 ? rect.center : null);
        expect(mark?.width, i == 1 ? 34 : null);
      }
    });
  }

  test('scrolled with some of the first row in view, the pictures go back from '
      'where their cells are, and the page with them', () {
    // The first row's middle is at 224 - 80, its end at 162.125.
    final open = _path(scroll: 80).at(1, cascades: false);
    expect(open.pageOffset, Offset.zero);
    expect(open.pictures[_reactions.first]!.rect.center.dy, _near(144));
    expect(open.pictures[_reactions.first]!.alpha, 1);
    // The top of the strip's picture, 209.5, less the cell's, 128.625.
    final half = _path(scroll: 80).at(0.5, cascades: false);
    expect(half.pageOffset.dy, _near(80.875 / 2));
    expect(half.pictures[_reactions.first]!.rect.center.dy, _near(184));
    final strip = _path(scroll: 80).at(0, cascades: false);
    expect(strip.pageOffset.dy, _near(80.875));
    expect(strip.pictures[_reactions.first]!.rect.center.dy, _near(224));
  });

  test('a row goes with its cells until none of it is under the tabs', () {
    // 91.5 + 36.25 - 36 of it to scroll.
    double moved(double scroll) =>
        _path(scroll: scroll).at(0, cascades: false).pageOffset.dy;
    expect(moved(91.7), greaterThan(90));
    expect(moved(91.8), 0);
  });

  test("under a search's results the pictures fade in too", () {
    final path = _path(results: true);
    for (final p in [0.0, 0.25, 0.5, 0.75, 1.0]) {
      final frame = path.at(p, cascades: false);
      expect(frame.pictures[_reactions.first]!.alpha, _near(1 - p));
      expect(frame.pictures[_reactions[1]]!.alpha, _near(1 - p));
    }
  });

  test('a strip that was pulled open gives its control back as the disc it is '
      'at rest: it only grows, up to 30, and does not jump', () {
    const pull = ChatMessageMenuStripPull();
    // Pulled to 1.1 the strip is 6.6 larger above and below.
    final held = ChatMessageMenuStripSlots(
      strip: _strip.inflate(6.6),
      slots: const {},
      control: _control(pull: 1.1),
      atRest: _path().from,
    );
    double heightAt(ChatMessageMenuStripSlots from, double progress) {
      final control = ReactionPickerPath(
        layout: _layout,
        room: _room,
        from: from,
        reactions: _reactions,
      ).at(progress, cascades: false).control!;
      return (30 + 2 * pull.grownBy(control.pull)) * control.scale;
    }

    // On the way out it goes as the pull left it.
    expect(heightAt(held, 0), _near(43.2));
    expect(heightAt(held, 0.5), _near(21.6));

    var before = 0.0;
    for (var i = 100; i >= 0; i--) {
      final now = heightAt(held.atRest, i / 100);
      expect(now, greaterThanOrEqualTo(before), reason: 'at $i');
      expect(now - before, lessThan(0.31), reason: 'at $i');
      before = now;
    }
    expect(before, 30);
  });

  test('past the end it goes on: the surface overshoots, nothing that faded '
      'comes back', () {
    final frame = _path().at(1.02, cascades: true);
    expect(frame.surface.height, _near(48 + 252 * 1.02));
    expect(frame.control!.alpha, 0);
    expect(frame.pageAlpha, 1);
  });

  group('the cascade', () {
    // Rows from the first: 224 + 36.25 a row; the surface's end is at
    // 248 + 166.375 p, on an overshoot of tension 0.5.
    final cascade = ReactionPickerCascade(_path());
    double at(int row, int ms) =>
        cascade.scaleAt(224 + 36.25 * row, Duration(milliseconds: ms));

    test('starts each row as the surface reaches its middle', () {
      // p = 1 + u²(1.5u + 0.5), u = t - 1, passes 0.0736, 0.2915, 0.5094 and
      // 0.7273 at 10, 42, 82 and 135 ms.
      for (final (row, start) in [
        (0, 1),
        (1, 10),
        (2, 42),
        (3, 82),
        (4, 135),
      ]) {
        expect(at(row, start - 2), 0, reason: '$row');
        expect(
          cascade.startOf(224 + 36.25 * row)!.inMilliseconds,
          closeTo(start, 2),
          reason: '$row',
        );
        // It overshoots, then is itself.
        expect(at(row, start + 210), greaterThan(1));
        expect(at(row, start + 353), 1);
      }
    });

    test('a quarter, half and three quarters into its own time', () {
      final start = cascade.startOf(224 + 36.25 * 2)!;
      double after(double part) =>
          cascade.scaleAt(224 + 36.25 * 2, start + _layout.cascade! * part);
      // 1 + u²(2u + 1), u = t - 1.
      expect(after(0.25), _near(0.71875));
      expect(after(0.5), _near(1));
      expect(after(0.75), _near(1.03125));
    });

    test('what the surface never reached is there once it is over', () {
      expect(cascade.scaleAt(700, const Duration(milliseconds: 790)), 0);
      expect(cascade.scaleAt(700, cascade.total), 1);
      expect(cascade.total, const Duration(milliseconds: 800));
    });
  });
}
