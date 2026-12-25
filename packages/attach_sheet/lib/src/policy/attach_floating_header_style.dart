import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// How far a page's content is scrolled under a floating header.
enum AttachHeaderScroll {
  /// At its top: nothing is under the header.
  top,

  /// Off its top, the first row still under the header.
  near,

  /// Further: the content runs under the header.
  away,
}

/// What a floating header's leading button does.
enum AttachHeaderLead {
  /// Closes the sheet (asking first while something is selected).
  close,

  /// Goes back from the selected-items preview to the grid.
  back,
}

/// What fades the content out under a floating header.
enum AttachHeaderEdge {
  /// Nothing.
  none,

  /// The sheet's background.
  plain,

  /// A dark shade, the title light over it.
  shade,
}

/// One state of a floating header: a row of the style's state table
/// ([AttachFloatingHeaderStyle.stateOf]).
@immutable
final class AttachFloatingHeaderState {
  /// A state.
  const AttachFloatingHeaderState({
    required this.lead,
    required this.showsTitle,
    required this.titleEnabled,
    required this.showsCount,
    required this.showsMore,
    required this.edge,
  });

  /// The leading button.
  final AttachHeaderLead lead;

  /// Whether the album's name shows.
  final bool showsTitle;

  /// Whether the name opens the album list, its arrow after it.
  final bool titleEnabled;

  /// Whether the count of the selection shows after the leading button.
  final bool showsCount;

  /// Whether the menu button shows at the end.
  final bool showsMore;

  /// What fades the content under the header.
  final AttachHeaderEdge edge;

  @override
  bool operator ==(Object other) =>
      other is AttachFloatingHeaderState &&
      other.lead == lead &&
      other.showsTitle == showsTitle &&
      other.titleEnabled == titleEnabled &&
      other.showsCount == showsCount &&
      other.showsMore == showsMore &&
      other.edge == edge;

  @override
  int get hashCode =>
      Object.hash(lead, showsTitle, titleEnabled, showsCount, showsMore, edge);

  @override
  String toString() =>
      'AttachFloatingHeaderState(${lead.name}, title: $showsTitle '
      '(enabled: $titleEnabled), count: $showsCount, more: $showsMore, '
      'edge: ${edge.name})';
}

/// A header of glass buttons floating over a page: the close or back button,
/// the selection's count, the album's name in the middle and the menu; the
/// page's content scrolls under it and fades out there.
///
/// What it shows is one table, [stateOf]: the display (the grid or the
/// selected-items preview), the selection, the scroll and an album switch on
/// one side, the parts on the other.
@immutable
final class AttachFloatingHeaderStyle {
  /// A style.
  const AttachFloatingHeaderStyle({
    required this.height,
    required this.side,
    required this.top,
    required this.button,
    required this.buttonGap,
    required this.iconSize,
    required this.titleMaxWidth,
    required this.titleSize,
    required this.titleRise,
    required this.titleRoom,
    required this.titleOnShade,
    required this.countSize,
    required this.countIconSize,
    required this.countIconStart,
    required this.countTextStart,
    required this.countTextEnd,
    required this.nearFrom,
    required this.awayFrom,
    required this.edgeHeight,
    required this.edgeOpacity,
    required this.edgeShade,
    required this.edgeFade,
    required this.controls,
    required this.controlScale,
    required this.edgeNear,
    required this.edgeAway,
    required this.titleChange,
    required this.titleShade,
    required this.albumHold,
    required this.previewFade,
  });

  /// The compact family's: 44 glass buttons 16 in, a semibold 17 title.
  static const AttachFloatingHeaderStyle compact = AttachFloatingHeaderStyle(
    height: 68,
    side: 16,
    top: 16,
    button: 44,
    buttonGap: 12,
    iconSize: 24,
    titleMaxWidth: 210,
    titleSize: 17,
    titleRise: 1,
    // The arrow's 24 box 1 after the name, 8 on both sides.
    titleRoom: 41,
    titleOnShade: Color(0xFFFFFFFF),
    countSize: 17,
    countIconSize: 20,
    countIconStart: 8,
    countTextStart: 27,
    countTextEnd: 11,
    nearFrom: 5,
    awayFrom: 30,
    edgeHeight: 80,
    edgeOpacity: 0.8,
    edgeShade: Color(0x73000000),
    edgeFade: [
      (0, 1),
      (0.108, 0.981),
      (0.202, 0.94),
      (0.3, 0.847),
      (0.397, 0.694),
      (0.498, 0.486),
      (0.599, 0.287),
      (0.697, 0.139),
      (0.791, 0.056),
      (1, 0),
    ],
    controls: MotionSpec(Duration(milliseconds: 250), Curves.easeInOut),
    controlScale: 0.01,
    edgeNear: MotionSpec(Duration(milliseconds: 250), Curves.easeInOut),
    edgeAway: MotionSpec(Duration(milliseconds: 500), Curves.easeInOut),
    titleChange: MotionSpec(Duration(milliseconds: 200), Curves.linear),
    titleShade: MotionSpec(Duration(milliseconds: 500), Curves.linear),
    albumHold: Duration(milliseconds: 100),
    previewFade: MotionSpec(Duration(milliseconds: 250), Curves.easeInOut),
  );

  /// The header's height: a page's content starts under it.
  final double height;

  /// From the buttons to the sheet's sides.
  final double side;

  /// From the sheet's top to the buttons.
  final double top;

  /// The diameter of the buttons, the count's height.
  final double button;

  /// Between the leading button and the count.
  final double buttonGap;

  /// The buttons' icons.
  final double iconSize;

  /// The widest the album's name gets.
  final double titleMaxWidth;

  /// The name's font size.
  final double titleSize;

  /// How far the name stands above the middle of the buttons.
  final double titleRise;

  /// What stands beside the name in its width: its arrow and the room round
  /// the two.
  final double titleRoom;

  /// The name's colour over the shade.
  final Color titleOnShade;

  /// The count's font size.
  final double countSize;

  /// The check before the count.
  final double countIconSize;

  /// From the count's start to its check.
  final double countIconStart;

  /// From the count's start to its number.
  final double countTextStart;

  /// From the count's number to its end.
  final double countTextEnd;

  /// The scroll offset from which the content is off its top.
  final double nearFrom;

  /// The scroll offset from which it runs under the header.
  final double awayFrom;

  /// The height of the fade under the header, from the sheet's top.
  final double edgeHeight;

  /// The fade's opacity where it is strongest.
  final double edgeOpacity;

  /// The fade's colour once the content runs under the header.
  final Color edgeShade;

  /// The fade's shape: its share of [edgeHeight] and its strength there.
  final List<(double, double)> edgeFade;

  /// The count and the menu button coming and going.
  final MotionSpec controls;

  /// The scale they come from.
  final double controlScale;

  /// The fade's change where the scroll crosses [nearFrom].
  final MotionSpec edgeNear;

  /// The fade's change where the scroll crosses [awayFrom].
  final MotionSpec edgeAway;

  /// The cross-fade to another album's name.
  final MotionSpec titleChange;

  /// The name's change of colour over the shade.
  final MotionSpec titleShade;

  /// How long after a switch of the album the header stays as at the top,
  /// while the new album takes the grid.
  final Duration albumHold;

  /// The cross-fade between the grid and the selected-items preview.
  final MotionSpec previewFade;

  /// Where [offset] puts a page's content.
  AttachHeaderScroll scrollOf(double offset) => offset < nearFrom
      ? AttachHeaderScroll.top
      : offset < awayFrom
      ? AttachHeaderScroll.near
      : AttachHeaderScroll.away;

  /// The state table.
  ///
  /// - [previewing]: the selected-items preview in the grid's place.
  /// - [count]: how many are selected.
  /// - [hasAlbums]: whether there is an album to choose; without one (no
  ///   access) the name opens nothing.
  /// - [scroll]: where the page's content is.
  /// - [switchingAlbum]: within [albumHold] of a switch.
  AttachFloatingHeaderState stateOf({
    required bool previewing,
    required int count,
    required bool hasAlbums,
    required AttachHeaderScroll scroll,
    required bool switchingAlbum,
  }) => previewing
      ? AttachFloatingHeaderState(
          lead: AttachHeaderLead.back,
          showsTitle: false,
          titleEnabled: false,
          showsCount: false,
          showsMore: count > 0,
          edge: AttachHeaderEdge.none,
        )
      : AttachFloatingHeaderState(
          lead: AttachHeaderLead.close,
          showsTitle: true,
          titleEnabled: hasAlbums,
          showsCount: count > 0,
          showsMore: count > 0,
          edge: switch (scroll) {
            AttachHeaderScroll.top => AttachHeaderEdge.none,
            AttachHeaderScroll.near => AttachHeaderEdge.plain,
            AttachHeaderScroll.away =>
              switchingAlbum ? AttachHeaderEdge.plain : AttachHeaderEdge.shade,
          },
        );
}
