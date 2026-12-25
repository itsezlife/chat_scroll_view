import 'dart:ui' show Offset, Rect, lerpDouble;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ReactionChipMetrics, ReactionChipPerson;
import 'package:chat_ui/src/reactions/reaction_chip_change.dart';
import 'package:flutter/foundation.dart';

/// A round hole in a picture: the one over it, its ring included.
typedef ReactionPersonCut = ({Offset center, double radius});

/// A person's picture in one [ReactionChipFrame].
@immutable
final class ReactionPersonFrame {
  /// [person] at [rect].
  const ReactionPersonFrame(
    this.person, {
    required this.rect,
    required this.scale,
    required this.alpha,
    required this.cuts,
  });

  /// Who.
  final ReactionChipPerson person;

  /// The picture before its [scale].
  final Rect rect;

  /// Its scale, about its own middle.
  final double scale;

  /// How much of it shows, the chip's own part included.
  final double alpha;

  /// What the pictures painted after this one cut out of it.
  final List<ReactionPersonCut> cuts;
}

/// Everything one chip paints at one moment of its row's change, in the
/// chip's coordinates, left to right. A right-to-left chip is its mirror.
///
/// The parts scale together about the chip's middle, and each is painted
/// with its own alpha: the chip is never faded as one picture.
@immutable
final class ReactionChipFrame {
  const ReactionChipFrame._({
    required this.scale,
    required this.alpha,
    required this.chosen,
    required double grown,
    required this.height,
    required this.picture,
    required this.count,
    required this.people,
  }) : _grown = grown;

  /// [chip] at [progress] of its row's change. Its picture is a [glyph]
  /// when no content draws it, which has no margin of its own.
  ///
  /// [grown] is how much of a pill that grows with a flight is there: from a
  /// circle at the chip's start to the whole.
  factory ReactionChipFrame.of(
    ReactionChipChange chip, {
    required double progress,
    required ReactionChipMetrics metrics,
    bool glyph = false,
    double grown = 1,
  }) {
    final shown = chip.shown.at(progress);
    final alpha = shown * grown;
    return ReactionChipFrame._(
      scale: _smallest + (1 - _smallest) * shown,
      alpha: alpha,
      chosen: chip.chosen.at(progress),
      grown: grown,
      height: metrics.height,
      picture: glyph ? chip.box.box : chip.box.picture,
      count: Offset(chip.countStart, -metrics.countLift),
      people: _peopleOf(chip, progress, alpha, metrics),
    );
  }

  static List<ReactionPersonFrame> _peopleOf(
    ReactionChipChange chip,
    double progress,
    double alpha,
    ReactionChipMetrics metrics,
  ) {
    final size = metrics.personSize;
    // From the last slot to the first; in a slot, who goes after who comes.
    final order = [...chip.people]
      ..sort(
        (a, b) => switch (b.slot - a.slot) {
          0 => (a.shown.to == 0 ? 1 : 0) - (b.shown.to == 0 ? 1 : 0),
          final slots => slots,
        },
      );
    final frames = <ReactionPersonFrame>[];
    var over = <ReactionPersonCut>[];
    // Backwards, so that each knows what is painted after it.
    for (final change in order.reversed) {
      final shown = change.shown.at(progress);
      final rect = Rect.fromLTWH(
        change.start.at(progress),
        (metrics.height - size) / 2,
        size,
        size,
      );
      frames.add(
        ReactionPersonFrame(
          change.person,
          rect: rect,
          scale: shown,
          alpha: shown * alpha,
          cuts: over,
        ),
      );
      if (change.slot < _lastSlot) {
        over = [
          ...over,
          (
            center: rect.center,
            radius: (size / 2 + metrics.personRing) * shown,
          ),
        ];
      }
    }
    return frames.reversed.toList(growable: false);
  }

  /// Where a chip is at [progress] between [from], where it was drawn when
  /// the change came, and [to]. One that comes is at its new place all along
  /// ([from] null), one that goes at its old one ([to] null).
  static Rect placeAt(Rect? from, Rect? to, double progress) =>
      switch ((from, to)) {
        (final from?, final to?) => Rect.fromLTWH(
          lerpDouble(from.left, to.left, progress)!,
          lerpDouble(from.top, to.top, progress)!,
          lerpDouble(from.width, to.width, progress)!,
          lerpDouble(from.height, to.height, progress)!,
        ),
        (final rect?, null) || (null, final rect?) => rect,
        (null, null) => Rect.zero,
      };

  /// The scale of a chip that is not there yet.
  static const double _smallest = 0.5;

  /// The last slot of a chip's people: its picture has nobody under it.
  static const int _lastSlot = 2;

  /// The chip's scale, about its middle.
  final double scale;

  /// How much shows of the pill, the picture and the count, each.
  final double alpha;

  /// How far the colours are towards the chosen ones.
  final double chosen;

  final double _grown;

  /// The chip's height.
  final double height;

  /// The pill's corners.
  double get radius => height / 2;

  /// The pill of a chip [width] wide now ([placeAt]).
  Rect pillIn(double width) =>
      Rect.fromLTWH(0, 0, height + (width - height) * _grown, height);

  /// The reaction's picture.
  final Rect picture;

  /// The start of the count's slot, and how far its line is from the chip's
  /// own.
  final Offset count;

  /// Who reacted, in the order painted.
  final List<ReactionPersonFrame> people;
}
