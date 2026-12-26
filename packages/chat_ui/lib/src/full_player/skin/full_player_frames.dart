import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size, TextDirection, lerpDouble;

import 'package:chat_ui/src/full_player/skin/full_player_specs.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:mpx_player/mpx_player.dart' show PlayerTimeRange;

/// Where the parts of the block of controls are.
final class FullPlayerControlsFrame extends Equatable {
  /// A frame with [rects].
  const FullPlayerControlsFrame(this.rects);

  /// The parts in a block of [width]. [hasCover] tells whether there is a
  /// picture to show, [totalWidth] how wide the second time is.
  factory FullPlayerControlsFrame.at(
    FullPlayerControlsSpec spec, {
    required double width,
    required bool hasCover,
    double totalWidth = 0,
    TextDirection direction = TextDirection.ltr,
  }) {
    final FullPlayerControlsSpec(
      :head,
      :line,
      :time,
      :transport,
      action: corner,
    ) = spec;
    final isTurned = head.mirrors && direction == TextDirection.rtl;
    // A rect of the track's side, given from its start.
    Rect side(double start, double top, double wide, double high) =>
        Rect.fromLTWH(isTurned ? width - start - wide : start, top, wide, high);
    final showsCover = hasCover || head.hasEmptyCover;
    final textWidth = math.max<double>(
      0,
      width - head.start - (showsCover ? head.endBesideCover : head.end),
    );
    final total = Rect.fromLTRB(
      width - time.inset - totalWidth,
      time.totalTop,
      width - time.inset,
      time.totalTop + time.height,
    );
    return FullPlayerControlsFrame({
      if (showsCover)
        FullPlayerPart.cover: side(
          head.coverAtEnd
              ? width - head.coverInset - head.cover
              : head.coverInset,
          head.coverTop,
          head.cover,
          head.cover,
        ),
      FullPlayerPart.title: side(
        head.start,
        head.titleTop,
        textWidth,
        head.titleHeight,
      ),
      FullPlayerPart.second: side(
        head.start,
        head.secondTop,
        textWidth,
        head.secondHeight,
      ),
      FullPlayerPart.line: Rect.fromLTRB(
        line.inset - line.reach,
        line.top,
        width - line.inset + line.reach,
        line.top + line.room,
      ),
      FullPlayerPart.elapsed: Rect.fromLTRB(
        time.inset,
        time.elapsedTop,
        math.max(time.inset, width / 2),
        time.elapsedTop + time.height,
      ),
      FullPlayerPart.total: total,
      FullPlayerPart.speed: Rect.fromLTWH(
        total.left - time.speedGap - time.speed.width,
        time.speedTop,
        time.speed.width,
        time.speed.height,
      ),
      ..._transport(transport, width),
      if (corner != null)
        corner.button.part: side(
          width - corner.end - corner.button.size,
          corner.top,
          corner.button.size,
          corner.button.size,
        ),
    });
  }

  static Map<FullPlayerPart, Rect> _transport(
    FullPlayerTransportSpec spec,
    double width,
  ) {
    final FullPlayerTransportSpec(:buttons, :top, :inset, :band) = spec;
    final sizes = [for (final button in buttons) button.size];
    // [from] to [to], as far from each other as they get between two edges.
    Map<FullPlayerPart, Rect> spread(int from, int to, double left, double w) {
      final taken = sizes.sublist(from, to).fold<double>(0, (a, b) => a + b);
      final count = to - from;
      final gap = count > 1 ? (w - taken) / (count - 1) : 0.0;
      var x = count > 1 ? left : left + (w - taken) / 2;
      final rects = <FullPlayerPart, Rect>{};
      for (var i = from; i < to; i++) {
        rects[buttons[i].part] = Rect.fromLTWH(x, top, sizes[i], sizes[i]);
        x += sizes[i] + gap;
      }
      return rects;
    }

    if (band == null || buttons.length < 3) {
      return spread(0, buttons.length, inset, width - inset * 2);
    }
    final wide = band.widthIn(width);
    return {
      buttons.first.part: Rect.fromLTWH(inset, top, sizes.first, sizes.first),
      ...spread(1, buttons.length - 1, (width - wide) / 2, wide),
      buttons.last.part: Rect.fromLTWH(
        width - inset - sizes.last,
        top,
        sizes.last,
        sizes.last,
      ),
    };
  }

  /// Where each part is; one without a room is not in it.
  final Map<FullPlayerPart, Rect> rects;

  @override
  List<Object?> get props => [rects];
}

/// The line that tells and moves the position, at one moment.
final class FullPlayerLineFrame extends Equatable {
  /// A frame of the given parts.
  const FullPlayerLineFrame({
    required this.track,
    required this.played,
    required this.buffered,
    required this.knobs,
    this.halo = 0,
  });

  /// The line of [spec] in a room of [size]. [progress] is the share that was
  /// heard, [held] how far the knob has grown under a finger. [jump] is the
  /// share of the way of the knob from where it was, [from], to where the next
  /// track has it.
  factory FullPlayerLineFrame.at(
    FullPlayerLineSpec spec,
    Size size, {
    required double progress,
    double held = 0,
    double jump = 1,
    double from = 0,
    List<PlayerTimeRange> buffered = const [],
    Duration? duration,
  }) {
    final (left, right) = (spec.reach, size.width - spec.reach);
    final top = spec.middle - spec.height / 2;
    double at(double share) => lerpDouble(left, right, share.clamp(0.0, 1.0))!;
    Rect part(double from, double to) =>
        Rect.fromLTRB(at(from), top, at(to), top + spec.height);
    final radius = lerpDouble(spec.knob, spec.knobHeld, held)!;
    Offset knob(double share) => Offset(at(share), spec.middle);
    final gone = Curves.easeInQuad.transform(math.min(1, jump * 3));
    final come = Curves.easeOutQuad.transform(jump);
    final length = duration?.inMicroseconds ?? 0;
    return FullPlayerLineFrame(
      track: part(0, 1),
      played: part(0, progress),
      buffered: [
        if (length > 0)
          for (final range in buffered)
            part(
              range.start.inMicroseconds / length,
              range.end.inMicroseconds / length,
            ),
      ],
      knobs: [
        if (radius > 0 && gone < 1)
          (at: knob(from), radius: radius * (1 - gone)),
        if (radius > 0) (at: knob(progress), radius: radius * come),
      ],
      halo: spec.halo * held,
    );
  }

  /// All of it.
  final Rect track;

  /// What was heard.
  final Rect played;

  /// What can play without waiting.
  final List<Rect> buffered;

  /// The knob: two while one shrinks and the other grows.
  final List<({Offset at, double radius})> knobs;

  /// The radius of the press around the last knob.
  final double halo;

  @override
  List<Object?> get props => [track, played, buffered, knobs, halo];
}

/// Where the sheet's surface is, and what is on its top.
final class FullPlayerSheetFrame extends Equatable {
  /// A frame of the given parts.
  const FullPlayerSheetFrame({
    required this.top,
    required this.radius,
    required this.handle,
    required this.isPinned,
    this.lowerRadius = 0,
    this.scale = 1,
    this.drop = 0,
  });

  /// The sheet on a screen of [size] with [statusBar] at its top. [listTop] is
  /// how far under the list's upper edge its content begins: less than zero
  /// once it was scrolled past it; [rest] what that is as the sheet opens.
  factory FullPlayerSheetFrame.at(
    FullPlayerSheetSpec spec,
    Size size, {
    required double statusBar,
    required double listTop,
    required double rest,
  }) {
    final header = spec.header;
    if (header == null) {
      final head = spec.headGap;
      final up = head <= 0 ? 1.0 : ((rest - listTop) / head).clamp(0.0, 1.0);
      final least = 1 - spec.float * 2 / size.width;
      final atRest = (size.height - size.height * least) / 2 - spec.float;
      return FullPlayerSheetFrame(
        top: statusBar + math.max(0, listTop),
        radius: spec.radius,
        lowerRadius: spec.float > 0 ? spec.radius * (1 - up) : 0,
        handle: 1,
        isPinned: false,
        scale: lerpDouble(least, 1, up)!,
        drop: atRest * (1 - up),
      );
    }
    final offset = math.max(header.rest, listTop);
    final top = header.height + offset - spec.headGap;
    final way = spec.headGap - header.rest;
    final up = way <= 0
        ? (offset <= header.rest ? 1.0 : 0.0)
        : ((header.height - top) / way).clamp(0.0, 1.0);
    return FullPlayerSheetFrame(
      top: top - (header.height - way) * up + statusBar * (1 - up),
      radius: spec.radius * (1 - up),
      handle: 1 - up,
      isPinned: offset <= header.shownFrom,
    );
  }

  /// The sheet's top.
  final double top;

  /// Its corners.
  final double radius;

  /// Its lower corners, while it floats.
  final double lowerRadius;

  /// How much of the handle is seen.
  final double handle;

  /// Whether the bar at the top shows.
  final bool isPinned;

  /// How large the page is drawn, about its middle.
  final double scale;

  /// How far down it is moved.
  final double drop;

  @override
  List<Object?> get props => [
    top,
    radius,
    lowerRadius,
    handle,
    isPinned,
    scale,
    drop,
  ];
}

/// The two pictures of a change at one moment.
final class FullPlayerCoverSwitchFrame extends Equatable {
  /// A frame of the given parts.
  const FullPlayerCoverSwitchFrame({
    required this.oldScale,
    required this.oldAlpha,
    required this.newScale,
    required this.newAlpha,
  });

  /// The frame [elapsed] after the track changed.
  factory FullPlayerCoverSwitchFrame.at(
    FullPlayerCoverSwitch motion,
    Duration elapsed,
  ) {
    double share(Duration from) => motion.half <= Duration.zero
        ? 1
        : ((elapsed - from).inMicroseconds / motion.half.inMicroseconds).clamp(
            0.0,
            1.0,
          );
    final out = share(Duration.zero);
    final come = Curves.easeOut.transform(share(motion.half));
    final fades = motion.fadesFrom;
    return FullPlayerCoverSwitchFrame(
      oldScale: lerpDouble(1, motion.smallest, Curves.easeIn.transform(out))!,
      oldAlpha: fades >= 1
          ? (out < 1 ? 1 : 0)
          : 1 - ((out - fades) / (1 - fades)).clamp(0.0, 1.0),
      newScale: lerpDouble(motion.smallest, 1, come)!,
      newAlpha: come,
    );
  }

  /// How large the old one is.
  final double oldScale;

  /// How much of it is seen.
  final double oldAlpha;

  /// How large the new one is.
  final double newScale;

  /// How much of it is seen.
  final double newAlpha;

  @override
  List<Object?> get props => [oldScale, oldAlpha, newScale, newAlpha];
}

/// The large picture at one moment.
final class FullPlayerCoverFrame extends Equatable {
  /// A frame of the given parts.
  const FullPlayerCoverFrame({
    required this.rect,
    required this.radius,
    required this.alpha,
    required this.blur,
  });

  /// The picture on a screen of [size], [t] of its way out of the small one,
  /// which is at [small] with corners of [smallRadius].
  factory FullPlayerCoverFrame.at(
    FullPlayerCoverSpec spec,
    Size size, {
    required double t,
    required Rect small,
    required double smallRadius,
  }) {
    final side = math.max<double>(
      0,
      math.min(size.shortestSide - spec.inset * 2, spec.most),
    );
    final whole = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side,
      height: side,
    );
    if (spec.flies) {
      return FullPlayerCoverFrame(
        rect: Rect.lerp(small, whole, t)!,
        radius: lerpDouble(smallRadius, spec.radius, t)!,
        alpha: 1,
        blur: spec.blur * t,
      );
    }
    return FullPlayerCoverFrame(
      rect: Rect.fromCenter(
        center: whole.center,
        width: side * lerpDouble(spec.from, 1, t)!,
        height: side * lerpDouble(spec.from, 1, t)!,
      ),
      radius: spec.radius,
      alpha: t,
      blur: spec.blur * t,
    );
  }

  /// Where it is.
  final Rect rect;

  /// Its corners.
  final double radius;

  /// How much of it is seen.
  final double alpha;

  /// The blur behind it.
  final double blur;

  @override
  List<Object?> get props => [rect, radius, alpha, blur];
}
