import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuPresentation, ChatMessageMenuStripLayout;
import 'package:flutter/widgets.dart';

/// What a [ReactionPickerLayout] places a picker for.
@immutable
final class ReactionPickerRoom {
  /// A picker out of [strip].
  const ReactionPickerRoom({
    required this.strip,
    required this.screen,
    required this.padding,
    required this.count,
    required this.flat,
    required this.packs,
    this.keyboard = 0,
    this.direction = TextDirection.ltr,
  });

  /// Where the strip is.
  final Rect strip;

  /// The screen.
  final Size screen;

  /// The screen's bars.
  final EdgeInsets padding;

  /// The height of the keyboard.
  final double keyboard;

  /// How many reactions there are beside the packs'.
  final int count;

  /// Whether they are one grid without a search field.
  final bool flat;

  /// Whether packs follow them.
  final bool packs;

  /// The reading direction.
  final TextDirection direction;
}

/// The measures and times of the full reaction picker, and its place on the
/// screen, for each presentation of the menu.
///
/// | | Phone | Desktop |
/// | --- | --- | --- |
/// | columns | 8 | as the strip's width takes |
/// | row | 36 | 32 |
/// | picture | 34 | 26 |
/// | size | 300 square, a flat grid as its rows up to 8 | the strip's width, up to 640 high with packs and 278 without |
/// | opens | 50 ms after the press, 350 ms | 40 ms after, 300 ms |
/// | closes into the strip | 350 ms, 30 ms after | none: it goes with the menu |
/// | corners | to 8 | to 8 with packs, else the strip's |
///
/// The first row stands where the strip was, the search field over it. The
/// picker keeps to the screen and rises over the keyboard.
@immutable
sealed class ReactionPickerLayout {
  const ReactionPickerLayout._({
    required this.strip,
    required this.sidePadding,
    required this.row,
    required this.delay,
    required this.open,
    required this.openCurve,
  });

  /// A phone's.
  const factory ReactionPickerLayout.mobile() = ReactionPickerLayout$Mobile;

  /// A desktop's.
  const factory ReactionPickerLayout.desktop() = ReactionPickerLayout$Desktop;

  /// The layout over a menu shown as [presentation].
  factory ReactionPickerLayout.of(
    ChatMessageMenuPresentation presentation,
  ) => switch (presentation) {
    ChatMessageMenuPresentation.sheet => const ReactionPickerLayout.mobile(),
    ChatMessageMenuPresentation.popup => const ReactionPickerLayout.desktop(),
  };

  /// The measures of the strip it grows from: its picture is the cell's.
  final ChatMessageMenuStripLayout strip;

  /// The room beside the cells.
  final double sidePadding;

  /// A row's height.
  final double row;

  /// How long after the press it starts to open.
  final Duration delay;

  /// How long it opens.
  final Duration open;

  /// The curve it opens on.
  final Curve openCurve;

  /// The height of the search field.
  static const double fieldExtent = 50;

  /// The height of a title.
  static const double headerExtent = 30;

  /// The room under the last row.
  static const double bottomPadding = 8;

  /// How long it waits before it closes into the strip.
  static const Duration closeDelay = Duration(milliseconds: 30);

  /// How long it closes into the strip.
  static const Duration close = Duration(milliseconds: 350);

  /// How long it fades with the menu.
  static const Duration fade = Duration(milliseconds: 150);

  /// How long it takes to move for the keyboard.
  static const Duration keyboardMove = Duration(milliseconds: 250);

  /// How many columns a picker of [width] has.
  int columnsIn(double width);

  /// The corner radius, open.
  double radiusOf(ReactionPickerRoom room);

  /// Where the picker stands, open, in [room].
  Rect rectIn(ReactionPickerRoom room);

  /// The room over the first row.
  static double _topOf(ReactionPickerRoom room) =>
      room.flat ? sideRoom : fieldExtent;

  /// The room over the first row of a flat grid.
  static const double sideRoom = 4;

  /// Where the first reactions' picture number [index] stands in a picker at
  /// [rect].
  Rect pictureAt(int index, Rect rect, ReactionPickerRoom room) {
    final columns = columnsIn(rect.width);
    final cell = (rect.width - 2 * sidePadding) / columns;
    final along = sidePadding + (index % columns + 0.5) * cell;
    return Rect.fromCenter(
      center: Offset(switch (room.direction) {
        TextDirection.ltr => rect.left + along,
        TextDirection.rtl => rect.right - along,
      }, rect.top + _topOf(room) + (index ~/ columns + 0.5) * row),
      width: strip.picture,
      height: strip.picture,
    );
  }

  // The top that puts the first row on the strip's.
  double _topOnStrip(ReactionPickerRoom room) =>
      room.strip.center.dy - _topOf(room) - row / 2;
}

/// [ReactionPickerLayout.mobile].
final class ReactionPickerLayout$Mobile extends ReactionPickerLayout {
  /// A phone's.
  const ReactionPickerLayout$Mobile()
    : super._(
        strip: ChatMessageMenuStripLayout.sheet,
        sidePadding: 5,
        row: 36,
        delay: const Duration(milliseconds: 50),
        open: const Duration(milliseconds: 350),
        openCurve: Curves.ease,
      );

  static const int _columns = 8;
  static const double _extent = 300;
  static const double _margin = 16;
  static const double _bottomMargin = 32;

  @override
  int columnsIn(double width) => _columns;

  @override
  double radiusOf(ReactionPickerRoom room) => 8;

  @override
  Rect rectIn(ReactionPickerRoom room) {
    final width = math.min(_extent, room.screen.width - 12);
    final rows = (room.count / _columns).ceil();
    final wanted = room.flat
        ? (rows <= 8 ? rows * row + 8 : 8 * row - 8)
        : width;
    final top = room.padding.top + _margin;
    final bottom =
        room.screen.height -
        math.max(room.padding.bottom, room.keyboard) -
        _bottomMargin;
    final height = math.max<double>(0, math.min(wanted, bottom - top));
    final left = switch (room.direction) {
      TextDirection.ltr => room.strip.left - 2,
      TextDirection.rtl => room.strip.right + 2 - width,
    };
    return Rect.fromLTWH(
      left.clamp(4, math.max(4, room.screen.width - 4 - width)),
      _topOnStrip(room).clamp(top, math.max(top, bottom - height)),
      width,
      height,
    );
  }
}

/// [ReactionPickerLayout.desktop].
final class ReactionPickerLayout$Desktop extends ReactionPickerLayout {
  /// A desktop's.
  const ReactionPickerLayout$Desktop()
    : super._(
        strip: ChatMessageMenuStripLayout.popup,
        sidePadding: 7,
        row: 32,
        delay: const Duration(milliseconds: 40),
        open: const Duration(milliseconds: 300),
        openCurve: Curves.easeOutCirc,
      );

  static const double _margin = 8;
  static const double _most = 640;
  static const double _mostWithoutPacks = 278;

  @override
  int columnsIn(double width) =>
      math.max(1, (width - 2 * sidePadding) ~/ strip.slot.width);

  @override
  double radiusOf(ReactionPickerRoom room) =>
      room.packs ? 8 : room.strip.height / 2;

  @override
  Rect rectIn(ReactionPickerRoom room) {
    final columns = columnsIn(room.strip.width);
    double rowsOf(int count) => (count / columns).ceil() * row;
    final content =
        ReactionPickerLayout._topOf(room) +
        (room.flat || room.count <= 16
            ? rowsOf(room.count)
            : rowsOf(16) +
                  ReactionPickerLayout.headerExtent +
                  rowsOf(room.count - 16)) +
        ReactionPickerLayout.bottomPadding;
    final most = room.packs ? _most : math.min(content, _mostWithoutPacks);
    final first = room.padding.top + _margin;
    final last = room.screen.height - room.padding.bottom - _margin;
    final wanted = math.max(first, _topOnStrip(room));
    // It grows down to the screen's end, and moves up only for as much as it
    // needs at least.
    final height = math.max(
      math.min(most, last - wanted),
      math.min(math.min(most, _mostWithoutPacks), last - first),
    );
    return Rect.fromLTWH(
      room.strip.left,
      math.max(first, math.min(wanted, last - height)),
      room.strip.width,
      height,
    );
  }
}
