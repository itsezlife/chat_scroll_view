import 'dart:ui' show lerpDouble;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuStripSlots;
import 'package:chat_ui/src/reactions/reaction_picker_layout.dart';
import 'package:content_model/content_model.dart' show Reaction;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:panel_catalog/panel_catalog.dart' show CatalogLeafMark;

/// One of the strip's pictures in a [ReactionPickerFrame]: where it is and how
/// opaque, and the box behind the user's own.
typedef ReactionPickerPicture = ({
  Rect rect,
  double alpha,
  Rect? mark,
  double markRadius,
});

/// The strip's control in a [ReactionPickerFrame], drawn as in a strip pulled
/// by [pull]: on the way out as far as it was, on the way back not at all.
typedef ReactionPickerControl = ({
  Rect rect,
  double pull,
  double scale,
  double alpha,
});

/// One frame of a picker on its way between the strip and its place.
///
/// Everything is on the screen, in the coordinates of the strip and of the
/// open picker. Nothing here paints or keeps time: [ReactionPickerPath.at]
/// says it for a progress, and the picker draws it.
@immutable
final class ReactionPickerFrame {
  const ReactionPickerFrame._({
    required this.surface,
    required this.radius,
    required this.pageOffset,
    required this.pageScale,
    required this.pagePivot,
    required this.pageAlpha,
    required this.picturesTop,
    required this.pictures,
    required this.control,
  });

  /// The picker's surface.
  final Rect surface;

  /// Its corners.
  final double radius;

  /// How far the page, laid out where the picker is open, is moved.
  final Offset pageOffset;

  /// How large the page is, about [pagePivot].
  final double pageScale;

  /// The point the page is scaled about, before [pageOffset].
  final Offset pagePivot;

  /// How opaque the page is.
  final double pageAlpha;

  /// Where the pictures are cut off: under the packs' tabs.
  final double picturesTop;

  /// The strip's pictures, in the strip's order.
  final Map<Reaction, ReactionPickerPicture> pictures;

  /// The strip's control, if it had one.
  final ReactionPickerControl? control;
}

/// The way of a picker between the strip it grows from and its place: every
/// [ReactionPickerFrame] of it.
final class ReactionPickerPath {
  /// The way from the strip [from] to where [layout] has the picker in [room].
  ///
  /// [reactions] are the picker's first ones, in the order of its cells;
  /// [chosen] are the user's own. The grid is scrolled by [scroll]: the
  /// pictures go to the cells that show, where they are, and one whose cell
  /// is scrolled away has none. Under [results] of a search they fade too.
  ReactionPickerPath({
    required this.layout,
    required this.room,
    required this.from,
    required this.reactions,
    this.chosen = const {},
    this.scroll = 0,
    this.results = false,
    Rect? open,
  }) : open = open ?? layout.rectIn(room) {
    for (final MapEntry(key: reaction, value: slot) in from.slots.entries) {
      final index = reactions.indexOf(reaction);
      if (index < 0) continue;
      // In the grid's box, however little of it.
      final cell = _cellAt(index);
      final top = this.open.top + (room.packs ? layout.tabsExtent : 0);
      if (cell.bottom <= top || cell.top >= this.open.bottom) continue;
      _cells[reaction] = index;
      _lead ??= (from: layout.strip.pictureIn(slot), to: _pictureIn(index));
    }
  }

  /// The picker's measures.
  final ReactionPickerLayout layout;

  /// What it is placed in.
  final ReactionPickerRoom room;

  /// The strip.
  final ChatMessageMenuStripSlots from;

  /// The first reactions of the picker.
  final List<Reaction> reactions;

  /// The user's own.
  final Set<Reaction> chosen;

  /// How far the grid is scrolled.
  final double scroll;

  /// Whether a search's results are over the grid.
  final bool results;

  /// The picker's place, open.
  final Rect open;

  // The cells the strip's pictures go to.
  final Map<Reaction, int> _cells = {};

  // The first picture with a cell: the page goes with it. Without one the page
  // stays where it is and is only cut by the surface.
  ({Rect from, Rect to})? _lead;

  Rect _cellAt(int index) =>
      layout.cellAt(index, open, room).translate(0, -scroll);

  Rect _pictureIn(int index) =>
      layout.pictureAt(index, open, room).translate(0, -scroll);

  /// The surface at [progress], which may pass 1.
  Rect surfaceAt(double progress) => Rect.lerp(from.strip, open, progress)!;

  /// How far the page is moved at [progress]; one that [cascades] is not moved
  /// across.
  Offset pageOffsetAt(double progress, {required bool cascades}) =>
      switch (_lead) {
        (:final from, :final to) => Offset(
          cascades ? 0 : lerpDouble(from.left - to.left, 0, progress)!,
          lerpDouble(from.top - to.top, 0, progress)!,
        ),
        null => Offset.zero,
      };

  /// The frame at [progress]: 0 in the strip, 1 open, past it on the way
  /// there. A page whose cells come in one by one ([cascades]) is opaque from
  /// the first frame, another fades with the progress.
  ReactionPickerFrame at(double progress, {required bool cascades}) {
    final clamped = clampDouble(progress, 0, 1);
    final surface = surfaceAt(progress);
    final lead = _lead;
    return ReactionPickerFrame._(
      surface: surface,
      radius: _notBelowZero(
        lerpDouble(
          from.atRest.strip.height / 2,
          layout.radiusOf(room),
          progress,
        )!,
      ),
      pageOffset: pageOffsetAt(progress, cascades: cascades),
      pageScale: switch (lead) {
        (:final from, :final to) => lerpDouble(
          from.width / to.width,
          1,
          progress,
        )!,
        null => 1,
      },
      pagePivot: lead?.to.topLeft ?? open.topLeft,
      pageAlpha: cascades ? 1 : clamped,
      picturesTop:
          surface.top + (room.packs ? layout.tabsExtent * progress : 0),
      pictures: {
        for (final MapEntry(key: reaction, value: slot) in from.slots.entries)
          reaction: _pictureAt(progress, surface, reaction, slot),
      },
      control: switch (from.control) {
        // It keeps to the end of what grows.
        (:final slot, :final pull, picture: _) => (
          rect: slot.shift(
            Offset(switch (room.direction) {
              TextDirection.ltr => surface.right - from.strip.right,
              TextDirection.rtl => surface.left - from.strip.left,
            }, 0),
          ),
          pull: pull,
          scale: 1 - clamped,
          alpha: 1 - clamped,
        ),
        null => null,
      },
    );
  }

  ReactionPickerPicture _pictureAt(
    double progress,
    Rect surface,
    Reaction reaction,
    Rect slot,
  ) {
    final own = chosen.contains(reaction);
    final start = layout.strip.pictureIn(slot);
    final index = _cells[reaction];
    final gone = 1 - clampDouble(progress, 0, 1);
    final disc = slot.width - 2;
    if (index == null) {
      // It keeps its place in the strip, whose corner the surface's is; the
      // room a pull made over the slots goes as the surface grows.
      final pulled = from.atRest.strip.top - from.strip.top;
      final along =
          surface.topLeft - from.strip.topLeft - Offset(0, pulled * progress);
      final rect = start.shift(along);
      return (
        rect: own ? _scaled(rect, layout.strip.chosenScale) : rect,
        alpha: gone,
        mark: own
            ? Rect.fromCenter(center: rect.center, width: disc, height: disc)
            : null,
        markRadius: own ? disc / 2 : 0,
      );
    }
    final alpha = results ? gone : 1.0;
    final end = _pictureIn(index);
    if (!own) {
      return (
        rect: Rect.lerp(start, end, progress)!,
        alpha: alpha,
        mark: null,
        markRadius: 0,
      );
    }
    final scale = lerpDouble(1, end.width / start.width, progress)!;
    final box = layout.cellAt(index, open, room).width - 2;
    final side = lerpDouble(disc, box / scale, progress)! * scale;
    return (
      rect: Rect.lerp(
        _scaled(start, layout.strip.chosenScale),
        _scaled(end, CatalogLeafMark.chosenScale),
        progress,
      )!,
      alpha: alpha,
      mark: Rect.fromCenter(
        center: Offset.lerp(start.center, end.center, progress)!,
        width: side,
        height: side,
      ),
      markRadius: _notBelowZero(
        lerpDouble(disc / 2, layout.markRadius, progress)! * scale,
      ),
    );
  }

  static double _notBelowZero(double value) => value < 0 ? 0 : value;

  static Rect _scaled(Rect rect, double scale) => Rect.fromCenter(
    center: rect.center,
    width: rect.width * scale,
    height: rect.height * scale,
  );
}

/// When each row of a picker comes in, and how large it is meanwhile: a row
/// starts from nothing as the growing surface reaches its middle, on a time
/// and a curve of its own.
final class ReactionPickerCascade {
  /// The cascade of a picker on its [path].
  ReactionPickerCascade(this.path);

  /// The picker's way.
  final ReactionPickerPath path;

  // Each middle's start, once asked: null for one the surface never reaches.
  final Map<double, Duration?> _starts = {};

  Duration get _own => path.layout.cascade ?? Duration.zero;

  /// How long it all takes: the opening, and a row that starts at its end.
  Duration get total => path.layout.open + _own;

  /// When what has its middle at [middle] on the screen, the picker open,
  /// starts after the opening did; null when the surface never reaches it.
  Duration? startOf(double middle) =>
      _starts.putIfAbsent(middle, () => _startOf(middle));

  Duration? _startOf(double middle) {
    final layout = path.layout;
    final last = layout.open.inMilliseconds;
    for (var ms = 1; ms <= last; ms++) {
      final progress = layout.openCurve.transform(ms / last);
      final surface = path.surfaceAt(progress);
      final now = middle + path.pageOffsetAt(progress, cascades: true).dy;
      if (now > surface.top && now < surface.bottom) {
        return Duration(milliseconds: ms);
      }
    }
    return null;
  }

  /// How large what has its middle at [middle] is, [elapsed] into the
  /// opening.
  double scaleAt(double middle, Duration elapsed) {
    if (elapsed >= total) return 1;
    final start = startOf(middle);
    if (start == null || elapsed < start) return 0;
    final own = _own.inMicroseconds;
    final part = own == 0 ? 1.0 : (elapsed - start).inMicroseconds / own;
    return part >= 1 ? 1 : path.layout.cascadeCurve.transform(part);
  }
}
