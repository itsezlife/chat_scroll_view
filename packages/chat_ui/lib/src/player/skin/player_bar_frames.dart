import 'dart:ui' show Rect, Size, lerpDouble;

import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:equatable/equatable.dart';

/// Where the two titles of a change are at one moment.
final class PlayerBarTextFrame extends Equatable {
  /// A frame of the given parts.
  const PlayerBarTextFrame({
    required this.oldWipe,
    required this.oldAlpha,
    required this.newWipe,
    required this.newAlpha,
  });

  /// The frame [elapsed] after the text changed. [from] is where the title that
  /// goes was, when the change before had not come to its end.
  factory PlayerBarTextFrame.at(
    PlayerBarTextSwitch motion,
    Duration elapsed, {
    PlayerBarTextFrame from = rest,
  }) => PlayerBarTextFrame(
    oldWipe: lerpDouble(from.newWipe, motion.wiped, motion.cover.at(elapsed))!,
    oldAlpha: from.newAlpha * (1 - motion.fadeOut.at(elapsed)),
    newWipe: lerpDouble(motion.wiped, 0, motion.uncover.at(elapsed))!,
    newAlpha: motion.fadeIn.at(elapsed),
  );

  /// The new title alone.
  static const PlayerBarTextFrame rest = PlayerBarTextFrame(
    oldWipe: 1,
    oldAlpha: 0,
    newWipe: 0,
    newAlpha: 1,
  );

  /// How much of the old title is wiped off, from its end.
  final double oldWipe;

  /// How much of it is seen.
  final double oldAlpha;

  /// How much of the new title is still covered, from its end.
  final double newWipe;

  /// How much of it is seen.
  final double newAlpha;

  @override
  List<Object?> get props => [oldWipe, oldAlpha, newWipe, newAlpha];
}

/// Where the line at the foot of the row is.
final class PlayerBarLineFrame extends Equatable {
  /// A line over [rect], [track] behind it.
  const PlayerBarLineFrame({required this.rect, required this.track});

  /// The line at [progress] in a row of [size]; [over] is how far it has grown
  /// under a pointer.
  factory PlayerBarLineFrame.at(
    PlayerBarLineSpec spec,
    Size size, {
    required double progress,
    double over = 0,
  }) {
    final height = lerpDouble(spec.height, spec.heightOver, over)!;
    final top = size.height - height;
    final (left, right) = (-spec.overhang, size.width + spec.overhang);
    Rect to(double end) => Rect.fromLTRB(left, top, end, size.height);
    return PlayerBarLineFrame(
      rect: to(lerpDouble(left, right, progress.clamp(0.0, 1.0))!),
      track: to(right),
    );
  }

  /// What was heard.
  final Rect rect;

  /// All of it.
  final Rect track;

  @override
  List<Object?> get props => [rect, track];
}

/// Where a swipe over the text has brought it.
final class PlayerBarSwipeFrame extends Equatable {
  /// A text moved by [offset]; let go now it goes [step] items on.
  const PlayerBarSwipeFrame({required this.offset, required this.step});

  /// The text after the finger went [dx] over a text of [width]; let go with
  /// [velocity], pixels a second.
  factory PlayerBarSwipeFrame.at(
    PlayerBarSwipeSpec spec, {
    required double dx,
    required double width,
    required bool hasPrevious,
    required bool hasNext,
    double velocity = 0,
  }) {
    final way = dx < 0 ? 1 : -1;
    final hasWay = dx < 0 ? hasNext : hasPrevious;
    if (dx == 0 || !hasWay) {
      return PlayerBarSwipeFrame(offset: dx * spec.resistance, step: 0);
    }
    final isBack = velocity * way > spec.velocity;
    final isFlung = -velocity * way > spec.velocity;
    final isFar = dx.abs() > width * spec.share;
    return PlayerBarSwipeFrame(
      offset: dx,
      step: !isBack && (isFar || isFlung) ? way : 0,
    );
  }

  /// How far the text is from its place.
  final double offset;

  /// Where letting go leads: 1 to the next item, -1 to the previous, 0 back.
  final int step;

  @override
  List<Object?> get props => [offset, step];
}
