import 'dart:math' as math;

import 'package:chat_scroll_view/src/reactions/reaction_chip_form.dart';
import 'package:chat_scroll_view/src/reactions/reaction_chip_policy.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// One chip of a [ReactionChipLayout]: its place in the row, and its parts'
/// places in the chip.
@immutable
final class ReactionChipBox {
  /// A placed chip.
  const ReactionChipBox({
    required this.rect,
    required this.box,
    required this.picture,
    required this.count,
    required this.people,
  });

  /// The chip, in the row's coordinates.
  final Rect rect;

  /// The square the picture is centred on, as large as a picture without a
  /// margin of its own; in the chip's coordinates, as the rest.
  final Rect box;

  /// The reaction's picture; past the chip's edges where its content has a
  /// margin.
  final Rect picture;

  /// The slot the count is centred in; null for a chip of pictures.
  final Rect? count;

  /// The people's pictures, in their order; empty for a chip with a count.
  final List<Rect> people;
}

/// Where a message's **reaction chips** go under it: each chip, the row's
/// size, and the message's time after the last chip or on a line of its own.
///
/// Pure: the row of chips lays itself out by it, and a bubble or a message
/// without one that places the row before it is laid out gets the same
/// answer from the same forms.
///
/// Right to left the row is mirrored: the first chip is at the right, a
/// chip's picture at its right. The time is then always on its own line.
@immutable
final class ReactionChipLayout {
  const ReactionChipLayout._({
    required this.size,
    required this.chips,
    required this.lastLineEnd,
    required this.time,
    required this.timeOnOwnLine,
  });

  /// The row of [forms], in the order drawn, at most [maxWidth] and at least
  /// [minWidth] wide.
  ///
  /// [countWidth] measures a count's text in the chip's style. [time] is the
  /// size of the message's time when the row has it; a bubble that packs the
  /// time itself reads [lastLineEnd]. [inBubble] starts the row before the
  /// text where the family does.
  factory ReactionChipLayout.of(
    List<ReactionChipForm> forms, {
    required ReactionChipPolicy policy,
    required double maxWidth,
    required double Function(String text) countWidth,
    double minWidth = 0,
    Size time = Size.zero,
    TextDirection textDirection = TextDirection.ltr,
    bool inBubble = true,
  }) {
    if (forms.isEmpty) return empty;
    final metrics = policy.metrics;
    final mirrored = textDirection == TextDirection.rtl;
    final shift = inBubble ? metrics.bubbleShift : 0.0;
    final boxes = [for (final form in forms) _boxOf(form, policy, countWidth)];
    // The line's width counts from the shifted start.
    final widest = math.max(
      minWidth + shift,
      math.min(maxWidth + shift, _hintOf(boxes, metrics)),
    );

    final chips = <ReactionChipBox>[];
    var x = 0.0;
    var y = 0.0;
    var width = 0.0;
    for (final box in boxes) {
      if (x > 0 && x + metrics.gap + box.rect.width > widest) {
        x = 0;
        y += metrics.height + metrics.gap;
      }
      if (x > 0) x += metrics.gap;
      chips.add(box._at(Offset(x - shift, y)));
      x += box.rect.width;
      width = math.max(width, x - shift);
    }
    final end = x - shift;
    var height = y + metrics.height;

    final hasTime = !time.isEmpty;
    final besideTime = end + metrics.timeGap + time.width;
    final ownLine = hasTime && (mirrored || besideTime > maxWidth);
    if (ownLine) {
      height += math.max(metrics.ownTimeLine, time.height);
      width = math.max(width, time.width);
    } else if (hasTime) {
      width = math.max(width, besideTime);
    }
    width = math.max(width, minWidth);

    return ReactionChipLayout._(
      size: Size(width, height),
      chips: List.unmodifiable([
        for (final chip in chips) mirrored ? chip._mirroredIn(width) : chip,
      ]),
      // Nothing goes after a mirrored line: it ends at the row's start.
      lastLineEnd: mirrored ? maxWidth : end + metrics.gap,
      time: hasTime
          ? Offset(mirrored ? 0 : width - time.width, height - time.height)
          : null,
      timeOnOwnLine: ownLine,
    );
  }

  /// No chips.
  static const ReactionChipLayout empty = ReactionChipLayout._(
    size: Size.zero,
    chips: [],
    lastLineEnd: 0,
    time: null,
    timeOnOwnLine: false,
  );

  static double _hintOf(
    List<ReactionChipBox> boxes,
    ReactionChipMetrics metrics,
  ) {
    final perLine = metrics.perLine;
    if (perLine == null) return double.infinity;
    final rows = (boxes.length / perLine).ceil();
    final columns = (boxes.length / rows).ceil();
    var widest = 0.0;
    for (var first = 0; first < boxes.length; first += columns) {
      final line = boxes.skip(first).take(columns);
      widest = math.max(
        widest,
        line.fold(
          -metrics.gap,
          (sum, box) => sum + metrics.gap + box.rect.width,
        ),
      );
    }
    return widest;
  }

  // The chip at the row's origin, left to right.
  static ReactionChipBox _boxOf(
    ReactionChipForm form,
    ReactionChipPolicy policy,
    double Function(String text) countWidth,
  ) {
    final metrics = policy.metrics;
    final (side, gap, countShift) = switch (form.reaction) {
      Reaction$Emoji() => (
        metrics.picture,
        metrics.pictureGap,
        metrics.countShift,
      ),
      Reaction$Custom() => (
        metrics.customPicture,
        metrics.customPictureGap,
        metrics.customCountShift,
      ),
    };
    final height = metrics.height;
    final box = Rect.fromLTWH(
      metrics.start,
      (height - metrics.box) / 2,
      metrics.box,
      metrics.box,
    );
    final (width, count, people) = switch (form) {
      ReactionChipForm$Count(:final count) => () {
        final text = countWidth(policy.countText(count)).ceilToDouble();
        return (
          box.right + gap + text + metrics.end,
          Rect.fromLTWH(
            box.right + gap + countShift,
            0,
            math.max(metrics.minCountSlot, text),
            height,
          ),
          const <Rect>[],
        );
      }(),
      ReactionChipForm$Pictures(:final people) => () {
        final places = [
          for (var i = 0; i < people.length; i++)
            Rect.fromLTWH(
              box.right + metrics.personLead + i * metrics.personStep,
              (height - metrics.personSize) / 2,
              metrics.personSize,
              metrics.personSize,
            ),
        ];
        final end = places.isEmpty ? box.right : places.last.right;
        // The room counts from the gap, which may be wider than the lead.
        final custom = gap - metrics.pictureGap;
        return (end + metrics.personTrail + custom, null, places);
      }(),
    };
    return ReactionChipBox(
      rect: Rect.fromLTWH(0, 0, width, height),
      box: box,
      picture: Rect.fromCenter(center: box.center, width: side, height: side),
      count: count,
      people: people,
    );
  }

  /// The row's size, the time included.
  final Size size;

  /// The chips, in the order drawn.
  final List<ReactionChipBox> chips;

  /// Where the last line ends for a time packed after it by the bubble: the
  /// last chip's edge and its gap, or the whole width when the line has no
  /// room for more.
  final double lastLineEnd;

  /// The time's place; null when the row was given none.
  final Offset? time;

  /// Whether the time is under the chips rather than after the last one.
  final bool timeOnOwnLine;
}

extension on ReactionChipBox {
  ReactionChipBox _at(Offset place) => ReactionChipBox(
    rect: rect.shift(place),
    box: box,
    picture: picture,
    count: count,
    people: people,
  );

  ReactionChipBox _mirroredIn(double row) {
    Rect flip(Rect part, double width) =>
        Rect.fromLTWH(width - part.right, part.top, part.width, part.height);
    final width = rect.width;
    return ReactionChipBox(
      rect: flip(rect, row),
      box: flip(box, width),
      picture: flip(picture, width),
      count: switch (count) {
        final count? => flip(count, width),
        null => null,
      },
      people: [for (final person in people) flip(person, width)],
    );
  }
}
