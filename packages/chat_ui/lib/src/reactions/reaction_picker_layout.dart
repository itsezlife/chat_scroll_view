import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuPresentation, ChatMessageMenuStripLayout;
import 'package:chrome_foundation/chrome_foundation.dart' show OvershootCurve;
import 'package:flutter/widgets.dart';
import 'package:panel_shell/panel_shell.dart' show PanelSearchFieldMetrics;

/// What a [ReactionPickerLayout] places a picker for.
@immutable
final class ReactionPickerRoom {
  /// A picker out of [strip].
  const ReactionPickerRoom({
    required this.strip,
    required this.screen,
    required this.padding,
    required this.count,
    this.field = true,
    this.packs = false,
    this.keyboard = 0,
    this.direction = TextDirection.ltr,
  });

  /// Where the strip is.
  final Rect strip;

  /// The screen.
  final Size screen;

  /// The screen's bars.
  final EdgeInsets padding;

  /// How far the keyboard reaches up from the screen's end.
  final double keyboard;

  /// How many reactions there are beside the packs'.
  final int count;

  /// Whether there is a search field.
  final bool field;

  /// Whether packs follow, with their tabs over it all.
  final bool packs;

  /// Whether it is one grid of the reactions and nothing else.
  bool get flat => !field && !packs;

  /// The reading direction.
  final TextDirection direction;
}

/// The measures and times of the full reaction picker, and its place on the
/// screen, for each presentation of the menu.
///
/// | | Phone | Desktop |
/// | --- | --- | --- |
/// | size | 300 square, a flat grid as its rows up to 8 | the strip's width, up to 640 high with packs and 278 without |
/// | columns | 8 | as the strip's width takes |
/// | cell | square, 36.25 | 32 high |
/// | picture | the cell less 2.75 around | the strip's, 26 |
/// | tabs of the packs | 36, 5 in | 36 |
/// | search field | a row of 52, its pill 8 in and 11 down | the panels' |
/// | a pack | three rows, then a press for the rest | all of it |
/// | titles | in the middle, 14 | at the start, the panels' 15 |
/// | opens | 50 ms after the press, 450 ms, past its size and back | 40 ms after, 300 ms |
/// | cells | row by row as the surface reaches them, 350 ms each | with the page, which fades in |
/// | closes into the strip | 350 ms, 30 ms after | none: it goes with the menu |
/// | corners | to 8 | to 8 with packs, else the strip's |
///
/// The first row stands where the strip was, the field and the tabs over it.
/// A phone's keeps its size for as long as it is open: search changes what is
/// in it, and the keyboard only moves it.
///
/// Every measure is a default of the constructor; a host gives a picker a
/// layout of its own to change some.
@immutable
sealed class ReactionPickerLayout {
  const ReactionPickerLayout._({
    required this.strip,
    required this.sidePadding,
    required this.gridTop,
    required this.bottomPadding,
    required this.flatPadding,
    required this.tabsExtent,
    required this.tabsInset,
    required this.tabRadius,
    required this.coverSize,
    required this.field,
    required this.headerExtent,
    required this.headersCentered,
    required this.headerFontSize,
    required this.markRadius,
    required this.packRows,
    required this.delay,
    required this.open,
    required this.openCurve,
    required this.cascade,
    required this.cascadeCurve,
    required this.closeDelay,
    required this.close,
    required this.closeCurve,
    required this.fade,
    required this.keyboardMove,
    required this.searchDelay,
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

  /// The measures of the strip it grows from.
  final ChatMessageMenuStripLayout strip;

  /// The room beside the cells.
  final double sidePadding;

  /// The room between the search field and the first row.
  final double gridTop;

  /// The room under the last row.
  final double bottomPadding;

  /// The room over the rows of a flat grid, and under them.
  final double flatPadding;

  /// The height of the packs' tabs.
  final double tabsExtent;

  /// How far in from either end the tabs start.
  final double tabsInset;

  /// The corners of the active tab's pill, or null for round ends.
  final double? tabRadius;

  /// The side of a pack's cover in its tab.
  final double coverSize;

  /// The measures of the search field.
  final PanelSearchFieldMetrics field;

  /// The height of a title.
  final double headerExtent;

  /// Whether titles sit in the middle.
  final bool headersCentered;

  /// The size of a title, or null for the panels'.
  final double? headerFontSize;

  /// The corners of the box behind a chosen reaction.
  final double markRadius;

  /// How many rows of a pack show until the user opens the rest, or null for
  /// all, the default: the packs are the user's own.
  final int? packRows;

  /// How long after the press it starts to open.
  final Duration delay;

  /// How long it opens.
  final Duration open;

  /// The curve it opens on.
  final Curve openCurve;

  /// How long a row of cells takes to come in once the surface reaches it as
  /// the picker opens; null for a page that fades in as a whole.
  final Duration? cascade;

  /// The curve a row comes in on.
  final Curve cascadeCurve;

  /// How long it waits before it closes into the strip.
  final Duration closeDelay;

  /// How long it closes into the strip.
  final Duration close;

  /// The curve it closes on.
  final Curve closeCurve;

  /// How long it fades with the menu.
  final Duration fade;

  /// How long it takes to move for a keyboard that is only known by where it
  /// ends up; one whose way is told frame by frame it follows.
  final Duration keyboardMove;

  /// How long typing pauses before a search runs.
  final Duration searchDelay;

  /// How many columns a picker of [width] has.
  int columnsIn(double width);

  /// A row's height in a picker of [width].
  double rowIn(double width);

  /// The side of a cell's picture in a picker of [width].
  double pictureSideIn(double width);

  /// The side of a cell's picture in a picker on [screen]: what a strip
  /// decodes a picture for that plays on in the picker.
  double pictureSideOn(Size screen);

  /// The corner radius, open.
  double radiusOf(ReactionPickerRoom room);

  /// Where the picker stands, open, in [room].
  Rect rectIn(ReactionPickerRoom room);

  /// The room over the first row.
  double topOf(ReactionPickerRoom room) => room.flat
      ? flatPadding
      : (room.packs ? tabsExtent : 0) +
            (room.field ? field.height : 0) +
            gridTop;

  /// The cell of the first reactions' number [index] in a picker at [rect].
  Rect cellAt(int index, Rect rect, ReactionPickerRoom room) {
    final columns = columnsIn(rect.width);
    final width = (rect.width - 2 * sidePadding) / columns;
    final row = rowIn(rect.width);
    final along = sidePadding + (index % columns + 0.5) * width;
    return Rect.fromCenter(
      center: Offset(switch (room.direction) {
        TextDirection.ltr => rect.left + along,
        TextDirection.rtl => rect.right - along,
      }, rect.top + topOf(room) + (index ~/ columns + 0.5) * row),
      width: width,
      height: row,
    );
  }

  /// The picture in that cell.
  Rect pictureAt(int index, Rect rect, ReactionPickerRoom room) {
    final side = pictureSideIn(rect.width);
    return Rect.fromCenter(
      center: cellAt(index, rect, room).center,
      width: side,
      height: side,
    );
  }

  // The top that puts the first row on the strip's.
  double _topOnStrip(ReactionPickerRoom room, double row) =>
      room.strip.center.dy - topOf(room) - row / 2;
}

/// [ReactionPickerLayout.mobile].
final class ReactionPickerLayout$Mobile extends ReactionPickerLayout {
  /// A phone's, each measure to be replaced.
  const ReactionPickerLayout$Mobile({
    super.strip = ChatMessageMenuStripLayout.sheet,
    super.sidePadding = 5,
    super.gridTop = 3.5,
    super.bottomPadding = 38,
    super.flatPadding = 4,
    super.tabsExtent = 36,
    super.tabsInset = 5,
    super.tabRadius = 8,
    super.coverSize = 20,
    super.field = const PanelSearchFieldMetrics(
      height: 52,
      pillMargin: 8,
      pillMarginTop: 11,
    ),
    super.headerExtent = 30,
    super.headersCentered = true,
    super.headerFontSize = 14,
    super.markRadius = 4,
    super.packRows,
    super.delay = const Duration(milliseconds: 50),
    super.open = const Duration(milliseconds: 450),
    super.openCurve = const OvershootCurve(0.5),
    super.cascade = const Duration(milliseconds: 350),
    super.cascadeCurve = const OvershootCurve(1),
    super.closeDelay = const Duration(milliseconds: 30),
    super.close = const Duration(milliseconds: 350),
    super.closeCurve = Curves.ease,
    super.fade = const Duration(milliseconds: 150),
    super.keyboardMove = const Duration(milliseconds: 250),
    super.searchDelay = const Duration(milliseconds: 425),
    this.columns = 8,
    this.extent = 300,
    this.radius = 8,
    this.pictureInset = 2.75,
    this.beforeStrip = -2,
    this.topMargin = 32,
    this.bottomMargin = 16,
    this.mostFlatRows = 8,
  }) : super._();

  /// How many cells a row has.
  final int columns;

  /// The side.
  final double extent;

  /// The corners, open.
  final double radius;

  /// The room around a picture in its cell.
  final double pictureInset;

  /// How far before the strip's start the picker starts; after it when
  /// negative.
  final double beforeStrip;

  /// The room over it, at least.
  final double topMargin;

  /// The room under it, over the keyboard too.
  final double bottomMargin;

  /// How many rows a flat grid shows at most.
  final int mostFlatRows;

  @override
  int columnsIn(double width) => columns;

  @override
  double rowIn(double width) => (width - 2 * sidePadding) / columns;

  @override
  double pictureSideIn(double width) => rowIn(width) - 2 * pictureInset;

  double _widthOn(Size screen) =>
      math.min(extent, screen.width - 2 * bottomMargin);

  @override
  double pictureSideOn(Size screen) => pictureSideIn(_widthOn(screen));

  @override
  double radiusOf(ReactionPickerRoom room) => radius;

  @override
  Rect rectIn(ReactionPickerRoom room) {
    final width = _widthOn(room.screen);
    final row = rowIn(width);
    final rows = (room.count / columns).ceil();
    final height = room.flat
        ? math.min(rows, mostFlatRows) * row + 2 * flatPadding
        : math.min(width, room.screen.height - topMargin - bottomMargin);
    final left = switch (room.direction) {
      TextDirection.ltr => room.strip.left - beforeStrip,
      TextDirection.rtl => room.strip.right + beforeStrip - width,
    };
    final highest = math.max(room.padding.top, topMargin);
    final lowest =
        room.screen.height - room.padding.bottom - bottomMargin - height;
    final top = math.max(highest, math.min(_topOnStrip(room, row), lowest));
    // The keyboard may push it higher than it would stand, up to the bars.
    final overKeyboard = room.keyboard <= 0
        ? top
        : math.max(
            math.min(room.padding.top, highest),
            room.screen.height - room.keyboard - bottomMargin - height,
          );
    return Rect.fromLTWH(
      left.clamp(0, math.max(0, room.screen.width - width)),
      math.min(top, overKeyboard),
      width,
      height,
    );
  }
}

/// [ReactionPickerLayout.desktop].
final class ReactionPickerLayout$Desktop extends ReactionPickerLayout {
  /// A desktop's, each measure to be replaced.
  const ReactionPickerLayout$Desktop({
    super.strip = ChatMessageMenuStripLayout.popup,
    super.sidePadding = 7,
    super.gridTop = 0,
    super.bottomPadding = 8,
    super.flatPadding = 4,
    super.tabsExtent = 36,
    super.tabsInset = 5,
    super.tabRadius,
    super.coverSize = 24,
    super.field = const PanelSearchFieldMetrics(),
    super.headerExtent = 30,
    super.headersCentered = false,
    super.headerFontSize,
    super.markRadius = 4,
    super.packRows,
    super.delay = const Duration(milliseconds: 40),
    super.open = const Duration(milliseconds: 300),
    super.openCurve = Curves.easeOutCirc,
    super.cascade,
    super.cascadeCurve = Curves.linear,
    super.closeDelay = const Duration(milliseconds: 30),
    super.close = const Duration(milliseconds: 350),
    super.closeCurve = Curves.ease,
    super.fade = const Duration(milliseconds: 150),
    super.keyboardMove = const Duration(milliseconds: 250),
    super.searchDelay = const Duration(milliseconds: 425),
    this.row = 32,
    this.radius = 8,
    this.margin = 8,
    this.most = 640,
    this.mostWithoutPacks = 278,
  }) : super._();

  /// A row's height.
  final double row;

  /// The corners, open, with packs.
  final double radius;

  /// The room over it and under it.
  final double margin;

  /// The height at most.
  final double most;

  /// The height at most without packs.
  final double mostWithoutPacks;

  @override
  int columnsIn(double width) =>
      math.max(1, (width - 2 * sidePadding) ~/ strip.slot.width);

  @override
  double rowIn(double width) => row;

  @override
  double pictureSideIn(double width) => strip.picture;

  @override
  double pictureSideOn(Size screen) => strip.picture;

  @override
  double radiusOf(ReactionPickerRoom room) =>
      room.packs ? radius : room.strip.height / 2;

  @override
  Rect rectIn(ReactionPickerRoom room) {
    final columns = columnsIn(room.strip.width);
    double rowsOf(int count) => (count / columns).ceil() * row;
    final content =
        topOf(room) +
        (room.flat || room.count <= 16
            ? rowsOf(room.count)
            : rowsOf(16) + headerExtent + rowsOf(room.count - 16)) +
        bottomPadding;
    final tallest = room.packs ? most : math.min(content, mostWithoutPacks);
    final first = room.padding.top + margin;
    final last = room.screen.height - room.padding.bottom - margin;
    final wanted = math.max(first, _topOnStrip(room, row));
    // It grows down to the screen's end, and moves up only for as much as it
    // needs at least.
    final height = math.max(
      math.min(tallest, last - wanted),
      math.min(math.min(tallest, mostWithoutPacks), last - first),
    );
    return Rect.fromLTWH(
      room.strip.left,
      math.max(first, math.min(wanted, last - height)),
      room.strip.width,
      height,
    );
  }
}
