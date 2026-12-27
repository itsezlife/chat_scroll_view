import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatMetaPacking;
import 'package:chrome_foundation/chrome_foundation.dart' show MediaStrings;
import 'package:content_model/content_model.dart';
import 'package:flutter/painting.dart';
import 'package:message_media/src/layout/media_corner_radii.dart';
import 'package:message_media/src/layout/media_file_row.dart';
import 'package:message_media/src/layout/media_layout.dart';
import 'package:message_media/src/layout/media_layout_input.dart';
import 'package:message_media/src/layout/media_layout_text.dart';
import 'package:message_media/src/layout/media_round_geometry.dart';
import 'package:message_media/src/layout/media_transcript.dart';
import 'package:message_media/src/layout/media_voice_parts.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/media_file_text.dart';
import 'package:message_media/src/policy/row/media_audio_row_policy.dart';
import 'package:message_media/src/policy/row/media_round_row_policy.dart';
import 'package:message_media/src/policy/row/media_row_clock.dart';
import 'package:message_media/src/policy/row/media_transcript_look.dart';
import 'package:message_media/src/policy/row/media_voice_row_policy.dart';
import 'package:meta/meta.dart';

// --- Row metrics ---

/// Where a row's name and info line sit vertically.
enum MediaFileTextPlacement {
  /// At the metrics' fixed name and info tops.
  fixed,

  /// The name and the info line together, centred on the leading control
  /// or thumbnail, the info line right under the name.
  centredOnLeading,
}

/// The geometry of one kind of file row: its height, its leading control
/// or thumbnail, and where its text starts.
///
/// Horizontal values count from the bubble body's left edge (a row spans the
/// bubble); vertical values from the row's own top. The bubble's vertical
/// padding around the media is the host bubble's.
@immutable
final class MediaFileRowMetrics {
  /// Metrics of the given values.
  const MediaFileRowMetrics({
    required this.height,
    required this.leading,
    required this.textLeft,
    required this.trailingPadding,
    this.nameTop = 0,
    this.infoTop = 0,
    this.linkTop,
    this.extraNameLineHeight = 0,
    this.heightGrowsWithNameLines = false,
    this.placement = MediaFileTextPlacement.fixed,
    this.infoGap = 0,
    this.centreShift = 0,
  });

  /// The row's height with a one-line name.
  final double height;

  /// The status control's rect, or the thumbnail's in a thumbnail row.
  final Rect leading;

  /// Where the name and info line start.
  final double textLeft;

  /// Room kept right of the text: the text wraps at
  /// `width − textLeft − trailingPadding`, and a bubble that widens to its
  /// text widens to `textLeft + text + trailingPadding`.
  final double trailingPadding;

  /// The name's top ([MediaFileTextPlacement.fixed]).
  final double nameTop;

  /// The info line's top under a one-line name ([MediaFileTextPlacement.fixed]).
  final double infoTop;

  /// The link line's top under a one-line name; null when the row draws no
  /// link line.
  final double? linkTop;

  /// How much each name line past the first moves the info and link lines
  /// down.
  final double extraNameLineHeight;

  /// Whether the row also grows by [extraNameLineHeight] per extra name
  /// line (a thumbnail row keeps the thumbnail's height).
  final bool heightGrowsWithNameLines;

  /// How the name and info line are placed.
  final MediaFileTextPlacement placement;

  /// The gap between the name and the info line when they are centred
  /// (negative overlaps the line boxes).
  final double infoGap;

  /// How far below the leading box's centre the centred text's centre sits
  /// ([MediaFileTextPlacement.centredOnLeading]).
  final double centreShift;

  /// A copy with the given values replaced.
  MediaFileRowMetrics copyWith({
    double? height,
    Rect? leading,
    double? textLeft,
    double? trailingPadding,
    double? nameTop,
    double? infoTop,
    double? linkTop,
    double? extraNameLineHeight,
    bool? heightGrowsWithNameLines,
    MediaFileTextPlacement? placement,
    double? infoGap,
    double? centreShift,
  }) => MediaFileRowMetrics(
    height: height ?? this.height,
    leading: leading ?? this.leading,
    textLeft: textLeft ?? this.textLeft,
    trailingPadding: trailingPadding ?? this.trailingPadding,
    nameTop: nameTop ?? this.nameTop,
    infoTop: infoTop ?? this.infoTop,
    linkTop: linkTop ?? this.linkTop,
    extraNameLineHeight: extraNameLineHeight ?? this.extraNameLineHeight,
    heightGrowsWithNameLines:
        heightGrowsWithNameLines ?? this.heightGrowsWithNameLines,
    placement: placement ?? this.placement,
    infoGap: infoGap ?? this.infoGap,
    centreShift: centreShift ?? this.centreShift,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaFileRowMetrics &&
      other.height == height &&
      other.leading == leading &&
      other.textLeft == textLeft &&
      other.trailingPadding == trailingPadding &&
      other.nameTop == nameTop &&
      other.infoTop == infoTop &&
      other.linkTop == linkTop &&
      other.extraNameLineHeight == extraNameLineHeight &&
      other.heightGrowsWithNameLines == heightGrowsWithNameLines &&
      other.placement == placement &&
      other.infoGap == infoGap &&
      other.centreShift == centreShift;

  @override
  int get hashCode => Object.hash(
    height,
    leading,
    textLeft,
    trailingPadding,
    nameTop,
    infoTop,
    linkTop,
    extraNameLineHeight,
    heightGrowsWithNameLines,
    placement,
    infoGap,
    centreShift,
  );
}

// --- Thumbnail corners ---

/// How a file row's thumbnail is rounded.
@immutable
sealed class MediaFileThumbCorners {
  const MediaFileThumbCorners._();

  /// The leading (left) corners follow the row cell's own radii, the
  /// trailing ones take [trailing].
  const factory MediaFileThumbCorners.leadingFromCell({double trailing}) =
      MediaFileThumbCorners$LeadingFromCell;

  /// Every corner [radius].
  const factory MediaFileThumbCorners.uniform(double radius) =
      MediaFileThumbCorners$Uniform;

  /// A corner at the bubble's outer corner (both of the cell's sides there
  /// on the bubble's edge) takes [large], every other [small].
  const factory MediaFileThumbCorners.byPosition({double small, double large}) =
      MediaFileThumbCorners$ByPosition;

  /// The thumbnail's radii in a cell rounded [cell] whose sides touch
  /// [neighbours] (both physical, before any mirroring).
  MediaCornerRadii radiiOf(MediaCornerRadii cell, MediaNeighbours neighbours);
}

/// [MediaFileThumbCorners.leadingFromCell].
final class MediaFileThumbCorners$LeadingFromCell
    extends MediaFileThumbCorners {
  /// Leading corners from the cell, trailing [trailing].
  const MediaFileThumbCorners$LeadingFromCell({this.trailing = 4}) : super._();

  /// The trailing corners' radius.
  final double trailing;

  @override
  MediaCornerRadii radiiOf(MediaCornerRadii cell, MediaNeighbours neighbours) =>
      MediaCornerRadii(
        topLeft: cell.topLeft,
        topRight: trailing,
        bottomRight: trailing,
        bottomLeft: cell.bottomLeft,
      );

  @override
  bool operator ==(Object other) =>
      other is MediaFileThumbCorners$LeadingFromCell &&
      other.trailing == trailing;

  @override
  int get hashCode =>
      Object.hash(MediaFileThumbCorners$LeadingFromCell, trailing);
}

/// [MediaFileThumbCorners.uniform].
final class MediaFileThumbCorners$Uniform extends MediaFileThumbCorners {
  /// Every corner [radius].
  const MediaFileThumbCorners$Uniform(this.radius) : super._();

  /// The radius.
  final double radius;

  @override
  MediaCornerRadii radiiOf(MediaCornerRadii cell, MediaNeighbours neighbours) =>
      MediaCornerRadii.all(radius);

  @override
  bool operator ==(Object other) =>
      other is MediaFileThumbCorners$Uniform && other.radius == radius;

  @override
  int get hashCode => Object.hash(MediaFileThumbCorners$Uniform, radius);
}

/// [MediaFileThumbCorners.byPosition].
final class MediaFileThumbCorners$ByPosition extends MediaFileThumbCorners {
  /// Small inside, large at the bubble's corners.
  const MediaFileThumbCorners$ByPosition({this.small = 4, this.large = 12})
    : super._();

  /// Inner corners.
  final double small;

  /// Corners at the bubble's outer corner.
  final double large;

  @override
  MediaCornerRadii radiiOf(MediaCornerRadii cell, MediaNeighbours neighbours) {
    double of(MediaNeighbour a, MediaNeighbour b) =>
        a == MediaNeighbour.bubbleEdge && b == MediaNeighbour.bubbleEdge
        ? large
        : small;
    return MediaCornerRadii(
      topLeft: of(neighbours.top, neighbours.left),
      topRight: of(neighbours.top, neighbours.right),
      bottomRight: of(neighbours.bottom, neighbours.right),
      bottomLeft: of(neighbours.bottom, neighbours.left),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MediaFileThumbCorners$ByPosition &&
      other.small == small &&
      other.large == large;

  @override
  int get hashCode =>
      Object.hash(MediaFileThumbCorners$ByPosition, small, large);
}

// --- Stack width ---

/// How wide a file stack's bubble is.
@immutable
sealed class MediaFileStackWidth {
  const MediaFileStackWidth._();

  /// The Android rule: a single file takes the max text width, widened to
  /// its text and caption; a stack `min(listWidth − 50 − avatar, 300)`;
  /// neither past the bubble's max content width.
  const factory MediaFileStackWidth.android({
    double stackInset,
    double avatarInset,
    double sideButtonInset,
    double stackMaxWidth,
    double captionPadding,
  }) = MediaFileStackWidth$Android;

  /// The iOS rule: the rows' text and control area, up to the bubble's max
  /// content width.
  const factory MediaFileStackWidth.ios() = MediaFileStackWidth$IOS;

  /// The desktop rule: the rows' content between [minWidth] and [maxWidth].
  const factory MediaFileStackWidth.desktop({
    double minWidth,
    double maxWidth,
  }) = MediaFileStackWidth$Desktop;

  /// The stack's width for [input], given the widest row's need [need]
  /// (`textLeft + text + trailingPadding`); [single] for one file.
  double widthOf(
    MediaLayoutInput input, {
    required bool single,
    required double need,
  });

  /// The width a file alone in its message needs for its caption.
  double captionNeedOf(MediaLayoutInput input) => input.captionWidth ?? 0;
}

/// [MediaFileStackWidth.android].
///
/// | Field | Value | Role |
/// | --- | --- | --- |
/// | [stackInset] | 50 | Taken from the list width for a stack |
/// | [avatarInset] | 52 | More taken beside an avatar |
/// | [sideButtonInset] | 20 | More taken with a side button |
/// | [stackMaxWidth] | 300 | A stack's cap |
/// | [captionPadding] | 31 | A single file widens to its caption + this |
final class MediaFileStackWidth$Android extends MediaFileStackWidth {
  /// The Android values.
  const MediaFileStackWidth$Android({
    this.stackInset = 50,
    this.avatarInset = 52,
    this.sideButtonInset = 20,
    this.stackMaxWidth = 300,
    this.captionPadding = 31,
  }) : super._();

  /// See the class table.
  final double stackInset;

  /// See the class table.
  final double avatarInset;

  /// See the class table.
  final double sideButtonInset;

  /// See the class table.
  final double stackMaxWidth;

  /// See the class table.
  final double captionPadding;

  @override
  double widthOf(
    MediaLayoutInput input, {
    required bool single,
    required double need,
  }) {
    // The bubble cannot be wider than its max content width: a row past it
    // would draw outside the bubble, its options with it.
    final most = math.min(input.availableWidth, input.contentWidth);
    if (!single) {
      final room =
          input.availableWidth -
          stackInset -
          (input.showsAvatar ? avatarInset : 0) -
          (input.hasSideButton ? sideButtonInset : 0);
      return math.max(0, math.min(math.min(room, stackMaxWidth), most));
    }
    return math.min(
      most,
      math.max(input.contentWidth, math.max(need, captionNeedOf(input))),
    );
  }

  @override
  double captionNeedOf(MediaLayoutInput input) => switch (input.captionWidth) {
    final width? => width + captionPadding,
    null => 0.0,
  };

  @override
  bool operator ==(Object other) =>
      other is MediaFileStackWidth$Android &&
      other.stackInset == stackInset &&
      other.avatarInset == avatarInset &&
      other.sideButtonInset == sideButtonInset &&
      other.stackMaxWidth == stackMaxWidth &&
      other.captionPadding == captionPadding;

  @override
  int get hashCode => Object.hash(
    MediaFileStackWidth$Android,
    stackInset,
    avatarInset,
    sideButtonInset,
    stackMaxWidth,
    captionPadding,
  );
}

/// [MediaFileStackWidth.ios].
final class MediaFileStackWidth$IOS extends MediaFileStackWidth {
  /// The iOS rule.
  const MediaFileStackWidth$IOS() : super._();

  @override
  double widthOf(
    MediaLayoutInput input, {
    required bool single,
    required double need,
  }) => math.min(input.contentWidth, need);

  @override
  bool operator ==(Object other) => other is MediaFileStackWidth$IOS;

  @override
  int get hashCode => (MediaFileStackWidth$IOS).hashCode;
}

/// [MediaFileStackWidth.desktop]: [minWidth] 268, [maxWidth] 430.
final class MediaFileStackWidth$Desktop extends MediaFileStackWidth {
  /// The desktop values.
  const MediaFileStackWidth$Desktop({this.minWidth = 268, this.maxWidth = 430})
    : super._();

  /// The narrowest file bubble.
  final double minWidth;

  /// The widest file bubble.
  final double maxWidth;

  @override
  double widthOf(
    MediaLayoutInput input, {
    required bool single,
    required double need,
  }) {
    final most = math.min(maxWidth, input.contentWidth);
    return need.clamp(math.min(minWidth, most), most);
  }

  @override
  bool operator ==(Object other) =>
      other is MediaFileStackWidth$Desktop &&
      other.minWidth == minWidth &&
      other.maxWidth == maxWidth;

  @override
  int get hashCode =>
      Object.hash(MediaFileStackWidth$Desktop, minWidth, maxWidth);
}

// --- Time ---

/// How the last file row grows to fit the message's time (the time sits on
/// the last file when nothing follows it).
///
/// When the time does not fit beside the info line (`width − reserve −
/// infoWidth < timeWidth`) the row grows by [wrapGrowth]; when it does, by
/// [inlineGrowth]. Rows with a thumbnail keep their height.
@immutable
final class MediaFileTimeGrowth {
  /// Growth of the given values.
  const MediaFileTimeGrowth({
    this.reserve = 122,
    this.wrapGrowth = 12,
    this.inlineGrowth = 4,
  });

  /// The row width the control, text inset and paddings take.
  final double reserve;

  /// Growth when the time takes a line of its own.
  final double wrapGrowth;

  /// Growth when the time fits beside the info line.
  final double inlineGrowth;

  /// The growth of a row [width] wide with an info line [infoWidth] wide and
  /// a time [timeWidth] wide.
  double growthOf({
    required double width,
    required double infoWidth,
    required double timeWidth,
  }) => width - reserve - infoWidth < timeWidth ? wrapGrowth : inlineGrowth;

  @override
  bool operator ==(Object other) =>
      other is MediaFileTimeGrowth &&
      other.reserve == reserve &&
      other.wrapGrowth == wrapGrowth &&
      other.inlineGrowth == inlineGrowth;

  @override
  int get hashCode => Object.hash(reserve, wrapGrowth, inlineGrowth);
}

// --- Row box ---

/// Which file rows draw their box (a square as large as a thumbnail, the
/// disc centred in it) and whether the box is filled while no picture is
/// drawn in it.
///
/// | Rule | Boxed rows | Box while no picture is drawn |
/// | --- | --- | --- |
/// | [everyRow] | every row, a file with nothing to show too | filled, the disc on it |
/// | [pictures] | a picture file (`image/*`, `video/mp4`) or one carrying a thumbnail | filled, the disc on it |
/// | [thumbnails] | a file carrying a thumbnail | not filled: the disc alone |
///
/// A row that is not boxed is its disc alone, at the plain row's insets.
enum MediaFileRowBox {
  /// Every row is boxed, the Android preset: a stack's rows are boxes that
  /// touch, whatever their files are.
  everyRow(fillsEmptyBox: true),

  /// A picture file or one carrying a thumbnail is boxed, the iOS preset.
  pictures(fillsEmptyBox: true),

  /// Only a file carrying a thumbnail is boxed and the box draws nothing
  /// under a picture not drawn yet, the desktop preset: a row with nothing
  /// to show is its disc.
  thumbnails(fillsEmptyBox: false);

  const MediaFileRowBox({required this.fillsEmptyBox});

  /// Whether a boxed row fills its box while no picture is drawn in it.
  final bool fillsEmptyBox;

  /// Whether the row of [item] is boxed.
  bool boxes(MediaItem item) => switch (this) {
    everyRow => true,
    pictures => MediaFileStackPolicy.hasThumbnail(item),
    thumbnails => item.descriptor.thumbnail != null,
  };
}

/// One item of a stack with what its row says and how, before it is placed.
typedef _PreparedRow = ({
  MediaItem item,
  bool thumbnail,
  String name,
  String info,
  TextStyle nameStyle,
  TextStyle infoStyle,
  TextStyle timeStyle,
  MediaAudioRowPolicy? audio,
  double clock,
});

/// An open transcript put under its row: its text, the line of the message's
/// time after it (0 for none), and the time's room on the last line.
typedef _PutTranscript = ({
  Rect rect,
  double timeLine,
  Size? time,
  bool keepsTop,
});

// --- Policy ---

/// How a platform lays files out: one row per file in a vertical stack,
/// never in a mosaic, each row with its own caption slot.
///
/// | Part | Android | iOS | Desktop |
/// | --- | --- | --- | --- |
/// | [width] | single: max text width, widened; stack: `min(list − 50 − avatar, 300)`; both ≤ content width | text + control area, ≤ content width | 268 to 430 |
/// | [plain] | 56 high, 44 control at (10, 6) (12 from the bubble's edge), text at 63, name + 4, info + 27 | 70 high (the file's box 15, 9, 15, 12, less 4), 44 control at (10, 13), text at 62, centred | 60 high, padding (12, 8, 10, 8), 44 thumb, skip 11, name 12, status 34 |
/// | [thumbnail] | 86 thumb at (0, 0) (2 from the bubble's edge), text at 96, name 8, info under it + 13 | 85 high, 74 thumb at (6, 6), text at 93, centred 2 under the thumb's centre | 84 high, padding (6, 6, 10, 6), 72 thumb, skip 14, name 11, status 31, link 55 |
/// | [groupedPlain] / [groupedThumbnail] | 54 high, control at (10, 7) / 86 high, thumbnails touching | as alone | padding (12, 5, 10, 5) / (6, 3, 10, 3), name 9 / 8, status 31 / 28, link 52 |
/// | Name | 15, 2 lines, middle ellipsis, + 16 per extra line | 16, 1 line (2 with a thumbnail) | 13 semibold, 1 line, tooltip when elided |
/// | Info | `"<size> <EXT>"`, 12 | size, 13, monospaced digits | size, 12 |
/// | [thumbCorners] | leading from the cell, trailing 4 | 8 | 4 small / 12 large |
/// | Stack | rows meet | rows meet (each file's box overlaps the last by 4) | rows meet, an extra footer line |
///
/// In a stack of two or more, rows take the grouped metrics, except at the
/// stack's outer edges: the first row keeps a lone row's margin above its
/// control or thumbnail, the last row a lone row's margin below it
/// ([layout]). A row's control or thumbnail therefore always fits inside
/// its own row.
/// | Time | last row + 12 or + 4 | + 4 without a thumbnail; beside a thumbnail, its width kept | — |
/// | RTL | not mirrored | not mirrored | mirrored |
///
/// Which rows are boxes, as large as a thumbnail with the disc centred,
/// is the policy's [box]: every row on Android, a picture file or one
/// carrying a thumbnail on iOS ([hasThumbnail]), a file carrying a
/// thumbnail on desktop.
@immutable
final class MediaFileStackPolicy {
  /// A policy of the given parts.
  const MediaFileStackPolicy({
    required this.width,
    required this.plain,
    required this.thumbnail,
    required this.text,
    required this.thumbCorners,
    this.groupedPlain,
    this.groupedThumbnail,
    this.controlExtent = 44,
    this.nameMaxLines = 1,
    this.nameMaxLinesWithThumbnail = 1,
    this.pullUp = 0,
    this.pullUpWithThumbnail = 0,
    this.trimBelow = 0,
    this.trimBelowWithThumbnail = 0,
    this.timeGrowth,
    this.footerLineHeight = 0,
    this.infoShowsExtension = false,
    this.tooltipWhenElided = false,
    this.mirrorsInRtl = false,
    this.box = MediaFileRowBox.pictures,
    this.namesUnnamedByKind = false,
    this.reservesProgressWidth = false,
    this.reservesTimeWidth = false,
    this.audio,
    this.voice,
    this.round,
    this.transcript,
  });

  /// The Android family's file rows.
  const MediaFileStackPolicy.android()
    : this(
        width: const MediaFileStackWidth.android(),
        // The disc 12 from the bubble's edge and the text 53 after it; a
        // thumbnail 2 from the edge (the media's own inset, so its outer
        // corners are concentric with the bubble's), the text 10 after it.
        // Horizontal values count from the media block, which sits at the
        // corner policy's 2 inset.
        plain: const MediaFileRowMetrics(
          height: 56,
          leading: Rect.fromLTWH(10, 6, 44, 44),
          textLeft: 63,
          trailingPadding: 41,
          nameTop: 10,
          infoTop: 33,
          extraNameLineHeight: 16,
          heightGrowsWithNameLines: true,
        ),
        thumbnail: const MediaFileRowMetrics(
          height: 86,
          leading: Rect.fromLTWH(0, 0, 86, 86),
          textLeft: 96,
          trailingPadding: 38,
          nameTop: 8,
          infoTop: 37,
          extraNameLineHeight: 16,
        ),
        // A row without a thumbnail inside a stack gives up 6 at each side
        // it shares with another row: the disc keeps its size and the row
        // stays around it. Thumbnails of a stack touch: each is its row.
        groupedPlain: const MediaFileRowMetrics(
          height: 54,
          leading: Rect.fromLTWH(10, 7, 44, 44),
          textLeft: 63,
          trailingPadding: 41,
          nameTop: 11,
          infoTop: 34,
          extraNameLineHeight: 16,
          heightGrowsWithNameLines: true,
        ),
        groupedThumbnail: const MediaFileRowMetrics(
          height: 86,
          leading: Rect.fromLTWH(0, 0, 86, 86),
          textLeft: 96,
          trailingPadding: 38,
          nameTop: 8,
          infoTop: 37,
          extraNameLineHeight: 16,
        ),
        text: const MediaFileText(nameSize: 15, infoSize: 12),
        thumbCorners: const MediaFileThumbCorners.leadingFromCell(),
        nameMaxLines: 2,
        nameMaxLinesWithThumbnail: 2,
        timeGrowth: const MediaFileTimeGrowth(),
        infoShowsExtension: true,
        box: MediaFileRowBox.everyRow,
      );

  /// The iOS family's file rows.
  ///
  /// Each file is its own box in the bubble, 9 in from its left edge, 12
  /// from its right and 15 from its top and bottom, and the next file's box
  /// overlaps it by 4. The block sits 2 in from the bubble on every side,
  /// so a row here is its file's box less 4 (2 + 2, or the overlap) and the
  /// rows meet.
  const MediaFileStackPolicy.ios()
    : this(
        width: const MediaFileStackWidth.ios(),
        // The control 3 into the box (12 from the bubble's edge), its text
        // 8 after it (64 from the edge).
        plain: const MediaFileRowMetrics(
          height: 70,
          leading: Rect.fromLTWH(10, 13, 44, 44),
          textLeft: 62,
          trailingPadding: 10,
          placement: MediaFileTextPlacement.centredOnLeading,
          infoGap: -1,
        ),
        // The thumbnail 1 left of the box and 7 above it (8 from the
        // bubble's edge and top), the text 86 into the box (95 from the
        // edge), centred on the box's 64 high content, 2 under the
        // thumbnail's centre.
        thumbnail: const MediaFileRowMetrics(
          height: 85,
          leading: Rect.fromLTWH(6, 6, 74, 74),
          textLeft: 93,
          trailingPadding: 10,
          placement: MediaFileTextPlacement.centredOnLeading,
          infoGap: -1,
          centreShift: 2,
        ),
        text: const MediaFileText(
          nameSize: 16,
          infoSize: 13,
          tabularDigits: true,
        ),
        thumbCorners: const MediaFileThumbCorners.uniform(8),
        nameMaxLinesWithThumbnail: 2,
        // The time takes a line of its own under a row without a
        // thumbnail, 10 into the box's bottom inset: its 14 less 10.
        timeGrowth: const MediaFileTimeGrowth(
          reserve: 0,
          wrapGrowth: 4,
          inlineGrowth: 4,
        ),
        namesUnnamedByKind: true,
        reservesProgressWidth: true,
        reservesTimeWidth: true,
      );

  /// The desktop family's file rows.
  const MediaFileStackPolicy.desktop()
    : this(
        width: const MediaFileStackWidth.desktop(),
        plain: const MediaFileRowMetrics(
          height: 60,
          leading: Rect.fromLTWH(12, 8, 44, 44),
          textLeft: 67,
          trailingPadding: 10,
          nameTop: 12,
          infoTop: 34,
        ),
        thumbnail: const MediaFileRowMetrics(
          height: 84,
          leading: Rect.fromLTWH(6, 6, 72, 72),
          textLeft: 92,
          trailingPadding: 10,
          nameTop: 11,
          infoTop: 31,
          linkTop: 55,
        ),
        groupedPlain: const MediaFileRowMetrics(
          height: 54,
          leading: Rect.fromLTWH(12, 5, 44, 44),
          textLeft: 67,
          trailingPadding: 10,
          nameTop: 9,
          infoTop: 31,
        ),
        groupedThumbnail: const MediaFileRowMetrics(
          height: 78,
          leading: Rect.fromLTWH(6, 3, 72, 72),
          textLeft: 92,
          trailingPadding: 10,
          nameTop: 8,
          infoTop: 28,
          linkTop: 52,
        ),
        text: const MediaFileText(
          nameSize: 13,
          nameWeight: FontWeight.w600,
          infoSize: 12,
        ),
        thumbCorners: const MediaFileThumbCorners.byPosition(),
        footerLineHeight: 13,
        tooltipWhenElided: true,
        mirrorsInRtl: true,
        box: MediaFileRowBox.thumbnails,
      );

  /// The bubble's width rule.
  final MediaFileStackWidth width;

  /// A row without a thumbnail.
  final MediaFileRowMetrics plain;

  /// A row with a thumbnail.
  final MediaFileRowMetrics thumbnail;

  /// A row without a thumbnail in a stack of two or more; null is [plain].
  final MediaFileRowMetrics? groupedPlain;

  /// A row with a thumbnail in a stack of two or more; null is [thumbnail].
  final MediaFileRowMetrics? groupedThumbnail;

  /// The status control's side.
  final double controlExtent;

  /// The name's lines in a row without a thumbnail.
  final int nameMaxLines;

  /// The name's lines in a row with a thumbnail.
  final int nameMaxLinesWithThumbnail;

  /// How far a row below the first moves up over the row above it (no
  /// thumbnail / thumbnail).
  final double pullUp;

  /// See [pullUp].
  final double pullUpWithThumbnail;

  /// How much a row above the last gives up at its bottom (no thumbnail /
  /// thumbnail); with [pullUp] it is the overlap between two rows.
  final double trimBelow;

  /// See [trimBelow].
  final double trimBelowWithThumbnail;

  /// The last row's growth for the time; null when the row keeps its
  /// height.
  final MediaFileTimeGrowth? timeGrowth;

  /// The extra line under a stack of two or more for views, signature or
  /// the edited mark (`MediaLayoutChrome.hasFooterInfo`); 0 for none.
  final double footerLineHeight;

  /// Whether the info line shows the extension after the size.
  final bool infoShowsExtension;

  /// Whether an elided name shows the full name in a tooltip.
  final bool tooltipWhenElided;

  /// Whether rows are mirrored in a right-to-left list.
  final bool mirrorsInRtl;

  /// The name and info line's type.
  final MediaFileText text;

  /// The thumbnail's corners.
  final MediaFileThumbCorners thumbCorners;

  /// Which rows draw their box, and whether an empty box is filled.
  final MediaFileRowBox box;

  /// Whether a file without a name shows the file kind
  /// (`MediaStrings.fileKind`) as its name. Off, the name is left empty.
  ///
  /// The name also sizes the bubble where the width follows the text (iOS):
  /// without it, a picture sent as a file before its name arrives drew a
  /// bubble as narrow as its thumbnail.
  final bool namesUnnamedByKind;

  /// Whether a row with a known size keeps the width of its progress line
  /// at its widest ([progressMeasure] as received and total), so the bubble
  /// does not grow when the bytes start to arrive.
  final bool reservesProgressWidth;

  /// Whether the last row of a thumbnail that carries the time keeps room
  /// for it beside the thumbnail (`textLeft + timeWidth + trailingPadding`):
  /// the time sits there, at the thumbnail's bottom, where the text would.
  final bool reservesTimeWidth;

  /// The form of an `audio` item's row, or null to lay it out as any file.
  /// A `MessageMediaPolicy` puts its own rows' here
  /// (`MessageMediaPolicy.rows`).
  final MediaAudioRowPolicy? audio;

  /// The form of a `voice` item's row, or null to lay it out as any file; a
  /// `MessageMediaPolicy` puts its own rows' here.
  final MediaVoiceRowPolicy? voice;

  /// The form of a `round` item, or null to lay it out as any file; a
  /// `MessageMediaPolicy` puts its own rows' here.
  final MediaRoundRowPolicy? round;

  /// The transcribe button of the items that have one
  /// (`MediaLayoutInput.transcripts`), or null for none.
  final MediaTranscriptLook? transcript;

  /// The size the widest progress line is measured at: three digits, a
  /// decimal and the unit, as the widest size a file row shows.
  static const int progressMeasure = 999 * 1024 * 1024 + 512 * 1024;

  /// [item]'s name as its row shows it, worded by the host's [strings].
  String nameOf(MediaItem item, MediaStrings strings) =>
      switch (item.descriptor.fileName) {
        final name? when name.isNotEmpty => name,
        _ when namesUnnamedByKind => strings.fileKind,
        _ => '',
      };

  /// Whether [item] draws a thumbnail: an `image/*` or `video/mp4` file, or
  /// one whose descriptor carries a thumbnail.
  static bool hasThumbnail(MediaItem item) {
    final descriptor = item.descriptor;
    return descriptor.thumbnail != null ||
        (descriptor.mimeType?.startsWith('image/') ?? false) ||
        descriptor.mimeType == 'video/mp4';
  }

  /// The upper-case extension of [fileName], or null when it has none.
  static String? extensionOf(String? fileName) {
    if (fileName == null) return null;
    final dot = fileName.lastIndexOf('.');
    if (dot <= 0 || dot == fileName.length - 1) return null;
    return fileName.substring(dot + 1).toUpperCase();
  }

  /// [item]'s info line at rest, worded by the host's [strings].
  String infoTextOf(MediaItem item, MediaStrings strings) =>
      strings.fileInfo(switch (item.descriptor.byteSize) {
        final bytes? => strings.size(bytes),
        null => null,
      }, infoShowsExtension ? extensionOf(item.descriptor.fileName) : null);

  /// The metrics of a row with or without a thumbnail, alone or [grouped].
  MediaFileRowMetrics metricsOf({
    required bool thumbnail,
    required bool grouped,
  }) => switch ((thumbnail, grouped)) {
    (true, true) => groupedThumbnail ?? this.thumbnail,
    (true, false) => this.thumbnail,
    (false, true) => groupedPlain ?? plain,
    (false, false) => plain,
  };

  /// The metrics of a row in a stack of [count] rows at [index]: a lone
  /// row's, or the grouped ones with the stack's outer edges kept as a lone
  /// row's (the first row's margin above its control or thumbnail, the last
  /// row's below it).
  ///
  /// The grouped metrics are a row between two others. Taking them for the
  /// first and last rows too would bring the stack's control or thumbnail
  /// nearer the bubble's edge than a single file's; giving every row the
  /// lone metrics and pulling rows up over each other instead put each
  /// thumbnail over its neighbour.
  MediaFileRowMetrics stackedMetricsOf({
    required bool thumbnail,
    required int index,
    required int count,
  }) => _stacked(
    metricsOf(thumbnail: thumbnail, grouped: false),
    metricsOf(thumbnail: thumbnail, grouped: true),
    index: index,
    count: count,
  );

  static MediaFileRowMetrics _stacked(
    MediaFileRowMetrics alone,
    MediaFileRowMetrics grouped, {
    required int index,
    required int count,
  }) {
    if (count < 2) return alone;
    var metrics = grouped;
    if (index == 0) {
      final above = alone.leading.top - metrics.leading.top;
      metrics = metrics.copyWith(
        height: metrics.height + above,
        leading: metrics.leading.translate(0, above),
        nameTop: metrics.nameTop + above,
        infoTop: metrics.infoTop + above,
        linkTop: switch (metrics.linkTop) {
          final linkTop? => linkTop + above,
          null => null,
        },
      );
    }
    if (index == count - 1) {
      final below =
          (alone.height - alone.leading.bottom) -
          (metrics.height - metrics.leading.bottom);
      metrics = metrics.copyWith(height: metrics.height + below);
    }
    return metrics;
  }

  /// The metrics of [audio]'s rows, alone or [grouped].
  MediaFileRowMetrics _audioMetricsOf(
    MediaAudioRowPolicy audio, {
    required bool grouped,
  }) {
    final look = audio.look;
    return grouped
        ? look.groupedMetrics ??
              look.metrics ??
              metricsOf(thumbnail: false, grouped: true)
        : look.metrics ?? metricsOf(thumbnail: false, grouped: false);
  }

  /// The width of [audio]'s clock at its widest over [item]: played to the
  /// end.
  static double _clockWidthOf(
    MediaAudioRowPolicy audio,
    MediaItem item,
    MediaLayoutText type,
    TextStyle style,
  ) {
    final clock = audio.clock;
    if (clock == null) return 0;
    final total = item.descriptor.duration ?? Duration.zero;
    return type
        .measureOf(
          TextSpan(
            text: clock.textOf(
              MediaPlaybackState.active(
                MediaPlaybackPhase.paused,
                position: total,
                duration: total,
              ),
            ),
            style: style,
          ),
        )
        .width;
  }

  /// The block of [items], a run of the layout: a round video's where this
  /// has a form of it ([round]), else a stack ([layout]).
  MediaBlock blockOf(
    List<MediaItem> items,
    MediaLayoutInput input, {
    required double top,
    required MediaNeighbour topSide,
    required MediaNeighbour bottomSide,
    required bool isLastBlock,
  }) {
    final round = this.round;
    final item = items.first;
    MediaBlock$FileStack stack() => layout(
      items,
      input,
      top: top,
      topSide: topSide,
      bottomSide: bottomSide,
      isLastBlock: isLastBlock,
    );
    if (round == null || item.kind != MediaItemKind.round) return stack();
    final open = _openOf(item, input) != null;
    final geometry = _roundOf(round, item, input);
    final hasButton = geometry.hasButton;
    final neighbours = MediaNeighbours(
      top: topSide,
      bottom: bottomSide,
      left: MediaNeighbour.bubbleEdge,
      right: MediaNeighbour.bubbleEdge,
    );
    if (open) {
      final MediaBlock$FileStack(:rect, :cells, :rows) = stack();
      return MediaBlock.round(
        rect: rect,
        cell: cells.single,
        geometry: geometry,
        row: rows.single,
        disc: rows.single.control.shift(cells.single.rect.topLeft),
        isOpen: true,
        transcript: hasButton ? input.transcripts[item.id] : null,
      );
    }
    return MediaBlock.round(
      rect: Offset(0, top) & geometry.size,
      cell: MediaCell(
        itemId: item.id,
        kind: item.kind,
        rect: geometry.circle.translate(0, top),
        neighbours: neighbours,
        radii: MediaCornerRadii.all(geometry.diameter / 2),
      ),
      geometry: geometry,
      transcript: hasButton ? input.transcripts[item.id] : null,
    );
  }

  /// Whether [item] stands in the row as a circle with nothing around it: a
  /// round video whose transcript is not open.
  bool isBare(MediaItem item, MediaLayoutInput input) =>
      round != null &&
      item.kind == MediaItemKind.round &&
      _openOf(item, input) == null;

  MediaRoundGeometry _roundOf(
    MediaRoundRowPolicy round,
    MediaItem item,
    MediaLayoutInput input,
  ) {
    final hasButton = _transcriptOf(item, input) != null;
    final window =
        input.displaySize ?? Size(input.availableWidth, input.availableWidth);
    final side = input.tabletMinSide ?? window.shortestSide;
    final idle = round.look.size.sizeOf(
      windowSide: side,
      widthClass: input.windowWidthClass,
      // The button may come later, and the circle stays as large.
      available: input.availableWidth - round.look.button.room,
    );
    final playing = input.playing.contains(item.id);
    final grown = switch (round.growth) {
      final growth? => growth.sizeOf(
        idle,
        window: window.width > window.height ? window : Size(side, side),
        rowWidth: input.availableWidth,
        keyboardUp: input.keyboardUp,
      ),
      null => idle,
    };
    final widest = input.growthWidth ?? input.availableWidth;
    return MediaRoundGeometry(
      look: round.look,
      idle: idle,
      grown: math.max(idle, math.min(grown, widest)),
      gutter: round.growth?.takesGutter ?? false ? input.gutter : 0,
      timeShift: round.growth?.timeShift ?? 0,
      growth: playing ? 1 : 0,
      standsRight:
          input.isOutgoing == (input.textDirection == TextDirection.ltr),
      hasButton: hasButton,
    );
  }

  /// Lays [items] out as one stack whose top is at [top], its outer top and
  /// bottom sides touching [topSide] and [bottomSide]; [isLastBlock] when
  /// nothing follows it in the layout (the time may sit on its last row).
  MediaBlock$FileStack layout(
    List<MediaItem> items,
    MediaLayoutInput input, {
    required double top,
    required MediaNeighbour topSide,
    required MediaNeighbour bottomSide,
    required bool isLastBlock,
  }) {
    final grouped = items.length > 1;
    final type = input.text;
    final nameStyle = text.nameOver(type.style);
    final infoStyle = text.infoOver(type.style);
    final prepared = <_PreparedRow>[
      for (final item in items)
        switch (item.kind == MediaItemKind.audio ? audio : null) {
          null when _voiceOf(item) != null => (
            item: item,
            thumbnail: false,
            name: '',
            info: '',
            nameStyle: nameStyle,
            infoStyle: infoStyle,
            timeStyle: infoStyle,
            audio: null,
            clock: 0.0,
          ),
          null => (
            item: item,
            thumbnail: box.boxes(item),
            name: nameOf(item, type.strings),
            info: infoTextOf(item, type.strings),
            nameStyle: nameStyle,
            infoStyle: infoStyle,
            timeStyle: infoStyle,
            audio: null,
            clock: 0.0,
          ),
          final audio => _preparedAudio(audio, item, type),
        },
    ];
    // The widest progress line, which a row with a known size keeps room
    // for where the policy says so.
    final progress = switch (reservesProgressWidth) {
      true =>
        type
            .measureOf(
              TextSpan(
                text: type.strings.fileProgress(
                  type.strings.size(progressMeasure),
                  type.strings.size(progressMeasure),
                ),
                style: infoStyle,
              ),
            )
            .width,
      false => 0.0,
    };
    var need = 0.0;
    final last = items.length - 1;
    for (final (index, row) in prepared.indexed) {
      if (_voiceOf(row.item) case final voice?) {
        need = math.max(need, _voiceWidthOf(voice, row.item, input));
        if (_openOf(row.item, input) case (final look, final shown)?) {
          final most = math.min(input.availableWidth, input.contentWidth);
          final sides = look.type.insets.horizontal;
          final text = type.measureOf(
            shown,
            maxWidth: most - sides,
            maxLines: _anyLines,
          );
          need = math.max(need, text.width.ceilToDouble() + sides);
        }
        continue;
      }
      final audio = row.audio;
      final metrics = audio == null
          ? metricsOf(thumbnail: row.thumbnail, grouped: grouped)
          : _audioMetricsOf(audio, grouped: grouped);
      final name = type.measureOf(
        TextSpan(text: row.name, style: row.nameStyle),
      );
      final info = type.measureOf(
        TextSpan(text: row.info, style: row.infoStyle),
      );
      final tellsBytes =
          row.item.descriptor.byteSize != null &&
          (audio?.infoTellsSize(row.item) ?? true);
      final infoWidth = math.max(
        tellsBytes ? math.max(info.width, progress) : info.width,
        row.clock,
      );
      final captionBelow =
          input.fileCaptionHeights.containsKey(row.item.id) ||
          (index == last &&
              input.captionPosition == MediaCaptionPosition.below);
      final time =
          reservesTimeWidth &&
              row.thumbnail &&
              index == last &&
              isLastBlock &&
              !captionBelow
          ? input.chrome.timeWidth
          : 0.0;
      need = math.max(
        need,
        metrics.textLeft +
            math.max(math.max(name.width, infoWidth), time) +
            metrics.trailingPadding,
      );
    }
    final lone = grouped ? null : prepared.first;
    final stackWidth = switch (lone?.audio?.look.minWidth) {
      _ when lone != null && _voiceOf(lone.item) != null => math.min(
        math.min(input.availableWidth, input.contentWidth),
        math.max(need, width.captionNeedOf(input)),
      ),
      final minWidth? => math.min(
        math.min(input.availableWidth, input.contentWidth),
        math.max(minWidth, math.max(need, width.captionNeedOf(input))),
      ),
      null => width.widthOf(input, single: !grouped, need: need),
    };

    final cells = <MediaCell>[];
    // Each of a stack that ends at a bottom known after the last of them.
    final rows = <MediaFileRow Function(double bottom)>[];
    var y = top;
    for (final (index, row) in prepared.indexed) {
      final voice = _voiceOf(row.item);
      final audio = row.audio;
      final metrics = audio == null
          ? stackedMetricsOf(
              thumbnail: row.thumbnail,
              index: index,
              count: items.length,
            )
          : _stacked(
              _audioMetricsOf(audio, grouped: false),
              _audioMetricsOf(audio, grouped: true),
              index: index,
              count: items.length,
            );
      // Rows meet, or overlap where the policy pulls them up; a row under the caption of the row above
      // starts at the caption's bottom.
      if (index > 0 &&
          !input.fileCaptionHeights.containsKey(prepared[index - 1].item.id)) {
        y -=
            (row.thumbnail ? pullUpWithThumbnail : pullUp) +
            (prepared[index - 1].thumbnail
                ? trimBelowWithThumbnail
                : trimBelow);
      }
      final textWidth = math.max<double>(
        0,
        stackWidth - metrics.textLeft - metrics.trailingPadding,
      );
      final name = type.measureOf(
        TextSpan(text: row.name, style: row.nameStyle),
        maxWidth: textWidth,
        maxLines:
            audio?.look.nameMaxLines ??
            (row.thumbnail ? nameMaxLinesWithThumbnail : nameMaxLines),
      );
      final info = type.measureOf(
        TextSpan(text: row.info, style: row.infoStyle),
      );
      final extra = (name.lines - 1) * metrics.extraNameLineHeight;
      final ownCaption = input.fileCaptionHeights[row.item.id];
      final captionBelow =
          ownCaption != null ||
          (index == last &&
              input.captionPosition == MediaCaptionPosition.below);
      final opened = _openOf(row.item, input);
      final endsStack = index == last && isLastBlock && !captionBelow;
      // Under an open transcript the time is the transcript's.
      final carriesTime = endsStack && opened == null;
      var height =
          metrics.height + (metrics.heightGrowsWithNameLines ? extra : 0);
      if (audio?.look.timeGrowth ?? timeGrowth case final growth?
          when carriesTime && !row.thumbnail) {
        height += growth.growthOf(
          width: stackWidth,
          infoWidth: audio == null || !audio.timeLine ? info.width : row.clock,
          timeWidth: input.chrome.timeWidth,
        );
      }
      final (nameRect, infoRect) = switch (metrics.placement) {
        MediaFileTextPlacement.fixed => (
          Rect.fromLTWH(
            metrics.textLeft,
            metrics.nameTop,
            textWidth,
            name.height,
          ),
          Rect.fromLTWH(
            metrics.textLeft,
            metrics.infoTop + extra,
            textWidth,
            info.height,
          ),
        ),
        MediaFileTextPlacement.centredOnLeading => _centred(
          metrics,
          textWidth,
          name,
          info,
        ),
      };
      final parts = voice == null
          ? null
          : _voicePartsOf(voice, row.item, input, width: stackWidth);
      if (voice != null && parts != null) {
        height = voice.look.metrics.height;
        if (voice.look.timeGrowth case final growth? when carriesTime) {
          height += growth.growthOf(
            width: stackWidth,
            infoWidth: parts.clock.width,
            timeWidth: input.chrome.timeWidth,
          );
        }
      }
      Rect? time;
      if (audio != null && audio.timeLine && audio.clock != null) {
        time = Rect.fromLTWH(
          metrics.textLeft,
          switch (metrics.linkTop) {
            final top? => top + extra,
            null => infoRect.bottom,
          },
          textWidth,
          type.measureOf(TextSpan(text: '0', style: row.timeStyle)).height,
        );
        height = math.max(height, time.bottom);
      }
      final seek = switch (audio?.seekLine) {
        _ when voice != null && parts != null => Rect.fromLTRB(
          parts.waveform.left,
          parts.waveform.top - voice.look.metrics.seekOutset,
          parts.waveform.right,
          parts.waveform.bottom + voice.look.metrics.seekOutset,
        ),
        final line? => () {
          final start = line.besideClock
              ? math.min(row.clock + line.clockGap, textWidth)
              : 0.0;
          return Rect.fromLTWH(
            metrics.textLeft + start,
            infoRect.center.dy - line.touchHeight / 2,
            textWidth - start,
            line.touchHeight,
          );
        }(),
        null => null,
      };
      final rect = Rect.fromLTWH(0, y, stackWidth, height);
      cells.add(
        MediaCell(
          itemId: row.item.id,
          kind: row.item.kind,
          rect: rect,
          neighbours: MediaNeighbours(
            top: index == 0 ? topSide : MediaNeighbour.item,
            bottom: index == last ? bottomSide : MediaNeighbour.item,
            left: MediaNeighbour.bubbleEdge,
            right: MediaNeighbour.bubbleEdge,
          ),
        ),
      );
      y = rect.bottom;
      _PutTranscript? put;
      void putTranscript() {
        if (opened case (final look, final shown)?) {
          final text = _putTranscriptOf(
            look,
            shown,
            input,
            top: y,
            width: stackWidth,
            endsBubble: endsStack && input.mediaIsBottom,
          );
          put = text;
          y = text.rect.bottom + look.type.insets.bottom + text.timeLine;
        }
      }

      final afterCaption = opened?.$1.place == MediaTranscriptPlace.afterRow;
      if (!afterCaption) putTranscript();
      Rect? captionSlot;
      if (ownCaption case final captionHeight?) {
        captionSlot = Rect.fromLTWH(0, y, stackWidth, captionHeight);
        y += captionHeight;
      }
      if (afterCaption) putTranscript();
      rows.add(
        (bottom) => MediaFileRow(
          itemId: row.item.id,
          hasThumbnail: row.thumbnail,
          leading: voice?.look.metrics.control ?? metrics.leading,
          control: voice != null
              ? voice.look.metrics.control
              : row.thumbnail
              ? Rect.fromCenter(
                  center: metrics.leading.center,
                  width: controlExtent,
                  height: controlExtent,
                )
              : metrics.leading,
          name: parts == null ? nameRect : parts.clock.topLeft & Size.zero,
          nameLines: name.lines,
          info: parts?.clock ?? infoRect,
          infoText:
              voice?.clock.textOf(
                const MediaPlaybackState.idle(),
                total: row.item.descriptor.duration,
              ) ??
              row.info,
          nameText: row.name,
          link: switch (metrics.linkTop) {
            final linkTop? when row.thumbnail && audio == null => Rect.fromLTWH(
              metrics.textLeft,
              linkTop + extra,
              textWidth,
              info.height,
            ),
            _ => null,
          },
          time: parts?.clock ?? time,
          seek: seek,
          voice: parts,
          captionSlot: captionSlot,
          transcript: parts?.transcriptButton == null
              ? null
              : input.transcripts[row.item.id],
          transcriptBox: switch (put) {
            final text? => MediaTranscriptBox(
              rect: text.rect,
              across: stackWidth,
              below: bottom - text.rect.bottom,
              time: text.time,
              keepsTop: text.keepsTop,
            ),
            null => null,
          },
          carriesTime: carriesTime,
          mirrorsInRtl: mirrorsInRtl,
        ),
      );
    }
    Rect? footer;
    final lastCaptionBelow =
        input.fileCaptionHeights.containsKey(items[last].id) ||
        input.captionPosition == MediaCaptionPosition.below;
    if (grouped &&
        isLastBlock &&
        footerLineHeight > 0 &&
        input.chrome.hasFooterInfo &&
        !lastCaptionBelow) {
      footer = Rect.fromLTWH(0, y, stackWidth, footerLineHeight);
      y += footerLineHeight;
    }
    return MediaBlock$FileStack(
      rect: Rect.fromLTWH(0, top, stackWidth, y - top),
      cells: cells,
      rows: [for (final row in rows) row(y)],
      footer: footer,
    );
  }

  // A round is laid out as a row only once its transcript is open, and then
  // as a voice message is.
  MediaVoiceRowPolicy? _voiceOf(MediaItem item) => switch (item.kind) {
    MediaItemKind.voice => voice,
    MediaItemKind.round when round != null => voice,
    _ => null,
  };

  /// The style of a voice row's time over [base].
  TextStyle voiceTimeOver(TextStyle base) =>
      text.infoOver(base).copyWith(fontSize: voice?.look.clockSize);

  // The transcribe button of [item], or null where it has none.
  MediaTranscriptLook? _transcriptOf(MediaItem item, MediaLayoutInput input) =>
      input.transcripts.containsKey(item.id) ? transcript : null;

  // A transcript has as many lines as it takes.
  static const int _anyLines = 1 << 20;

  // The open transcript of [item] as it is drawn, or null.
  (MediaTranscriptLook, TextSpan)? _openOf(
    MediaItem item,
    MediaLayoutInput input,
  ) {
    final look = _voiceOf(item) == null ? null : _transcriptOf(item, input);
    final text = input.transcripts[item.id]?.text;
    final shown = text?.shownIn(input.text.strings);
    if (look == null || text == null || shown == null) return null;
    return (
      look,
      TextSpan(
        text: shown,
        style: look.type.over(input.text.style, notice: text.isNotice),
      ),
    );
  }

  // The text of [shown] at [top], and the room it keeps for the message's time
  // when it [endsBubble].
  static _PutTranscript _putTranscriptOf(
    MediaTranscriptLook look,
    TextSpan shown,
    MediaLayoutInput input, {
    required double top,
    required double width,
    required bool endsBubble,
  }) {
    final insets = look.type.insets;
    final room = math.max<double>(0, width - insets.horizontal);
    final text = input.text.measureOf(
      shown,
      maxWidth: room,
      maxLines: _anyLines,
    );
    final Size(width: time, height: timeHeight) = endsBubble
        ? input.chrome.timeLine
        : Size.zero;
    final line = time > 0
        ? math.max(timeHeight, input.text.measureOf(shown).height)
        : 0.0;
    final besideLast = ChatMetaPacking.fitsLastLine(
      lineEnd: text.lastWidth ?? room,
      spacing: look.type.timeGap,
      meta: time,
      available: room,
    );
    return (
      rect: Rect.fromLTWH(insets.left, top + insets.top, room, text.height),
      timeLine: besideLast ? 0.0 : line,
      time: time > 0 && besideLast
          ? Size(time + look.type.timeGap, line)
          : null,
      keepsTop: look.keepsTop(
        text.height,
        listHeight: input.listHeight ?? input.displayHeight,
      ),
    );
  }

  static bool _showsSpeed(MediaVoiceRowPolicy voice, MediaItem item) =>
      voice.speed.onRow && !item.lifetime.isLimited;

  double _voiceButtonsOf(
    MediaVoiceRowPolicy voice,
    MediaItem item,
    MediaLayoutInput input,
  ) =>
      (_transcriptOf(item, input)?.room ?? 0) +
      (_showsSpeed(voice, item) ? voice.look.speed.room : 0);

  // The time line at its widest: at rest, or played to the end.
  MediaTextSize _voiceClockOf(
    MediaVoiceRowPolicy voice,
    MediaItem item,
    MediaLayoutText type,
  ) {
    final total = item.descriptor.duration ?? Duration.zero;
    final style = voiceTimeOver(type.style);
    MediaTextSize sizeOf(MediaPlaybackState state) => type.measureOf(
      TextSpan(
        text: voice.clock.textOf(state, total: item.descriptor.duration),
        style: style,
      ),
    );
    final rest = sizeOf(const MediaPlaybackState.idle());
    final end = sizeOf(
      MediaPlaybackState.active(
        MediaPlaybackPhase.paused,
        position: voice.clock.active == MediaClockForm.remaining
            ? Duration.zero
            : total,
      ),
    );
    return rest.width > end.width ? rest : end;
  }

  double _voiceWidthOf(
    MediaVoiceRowPolicy voice,
    MediaItem item,
    MediaLayoutInput input,
  ) {
    final metrics = voice.look.metrics;
    final bars = voice.bars;
    final length = item.descriptor.duration ?? Duration.zero;
    final buttons = _voiceButtonsOf(voice, item, input);
    final own =
        bars.widthOf(length, input.windowWidthClass) ??
        switch (bars.maxCount) {
          final most? => most * bars.step,
          null => null,
        };
    return voice.look.width.widthOf((
      available: math.min(input.availableWidth, input.contentWidth),
      length: length,
      clock: _voiceClockOf(voice, item, input.text).width,
      status: input.chrome.timeWidth,
      outgoing: input.isOutgoing,
      buttons: buttons,
      full: own == null
          ? null
          : metrics.waveformLeft + own + metrics.waveformTrailing + buttons,
    ));
  }

  MediaVoiceParts _voicePartsOf(
    MediaVoiceRowPolicy voice,
    MediaItem item,
    MediaLayoutInput input, {
    required double width,
  }) {
    final look = voice.look;
    final metrics = look.metrics;
    final room = math.max<double>(
      0,
      width -
          metrics.waveformLeft -
          metrics.waveformTrailing -
          _voiceButtonsOf(voice, item, input),
    );
    final own = voice.bars.widthOf(
      item.descriptor.duration ?? Duration.zero,
      input.windowWidthClass,
    );
    final clock = _voiceClockOf(voice, item, input.text);
    final transcript = _transcriptOf(item, input);
    final end = width - metrics.buttonTrailing;
    return MediaVoiceParts(
      waveform: Rect.fromLTWH(
        metrics.waveformLeft,
        metrics.waveformTop,
        own == null ? room : math.min(own, room),
        voice.bars.maxHeight,
      ),
      clock: metrics.clock & Size(clock.width, clock.height),
      mark: look.dot,
      once: item.lifetime.isLimited,
      speed: _showsSpeed(voice, item)
          ? Offset(
                  end - (transcript?.room ?? 0) - look.speed.size.width,
                  metrics.buttonTop,
                ) &
                look.speed.size
          : null,
      transcriptButton: transcript == null
          ? null
          : Offset(end - transcript.button.width, metrics.buttonTop) &
                transcript.button,
    );
  }

  _PreparedRow _preparedAudio(
    MediaAudioRowPolicy audio,
    MediaItem item,
    MediaLayoutText type,
  ) {
    final info = audioText.infoOver(type.style);
    final time = audioTimeOver(type.style);
    return (
      item: item,
      thumbnail: false,
      name: audio.nameOf(item, type.strings),
      info: audio.infoOf(item, type.strings),
      nameStyle: audioText.nameOver(type.style),
      infoStyle: info,
      timeStyle: time,
      audio: audio,
      clock: _clockWidthOf(audio, item, type, audio.timeLine ? time : info),
    );
  }

  /// The type of an audio row's name and info line.
  MediaFileText get audioText => audio?.look.text ?? text;

  /// The style of an audio row's time line over [base].
  TextStyle audioTimeOver(TextStyle base) =>
      audioText.infoOver(base).copyWith(fontSize: audio?.look.timeSize);

  static (Rect, Rect) _centred(
    MediaFileRowMetrics metrics,
    double textWidth,
    MediaTextSize name,
    MediaTextSize info,
  ) {
    final nameTop =
        metrics.leading.center.dy +
        metrics.centreShift -
        (name.height + metrics.infoGap + info.height) / 2;
    return (
      Rect.fromLTWH(metrics.textLeft, nameTop, textWidth, name.height),
      Rect.fromLTWH(
        metrics.textLeft,
        nameTop + name.height + metrics.infoGap,
        textWidth,
        info.height,
      ),
    );
  }

  /// A copy with the given parts replaced.
  MediaFileStackPolicy copyWith({
    MediaFileStackWidth? width,
    MediaFileRowMetrics? plain,
    MediaFileRowMetrics? thumbnail,
    MediaFileRowMetrics? groupedPlain,
    MediaFileRowMetrics? groupedThumbnail,
    double? controlExtent,
    int? nameMaxLines,
    int? nameMaxLinesWithThumbnail,
    double? pullUp,
    double? pullUpWithThumbnail,
    double? trimBelow,
    double? trimBelowWithThumbnail,
    MediaFileTimeGrowth? timeGrowth,
    double? footerLineHeight,
    bool? infoShowsExtension,
    bool? tooltipWhenElided,
    bool? mirrorsInRtl,
    MediaFileText? text,
    MediaFileThumbCorners? thumbCorners,
    MediaFileRowBox? box,
    bool? namesUnnamedByKind,
    bool? reservesProgressWidth,
    bool? reservesTimeWidth,
    MediaAudioRowPolicy? audio,
    MediaVoiceRowPolicy? voice,
    MediaRoundRowPolicy? round,
    MediaTranscriptLook? transcript,
  }) => MediaFileStackPolicy(
    width: width ?? this.width,
    plain: plain ?? this.plain,
    thumbnail: thumbnail ?? this.thumbnail,
    groupedPlain: groupedPlain ?? this.groupedPlain,
    groupedThumbnail: groupedThumbnail ?? this.groupedThumbnail,
    controlExtent: controlExtent ?? this.controlExtent,
    nameMaxLines: nameMaxLines ?? this.nameMaxLines,
    nameMaxLinesWithThumbnail:
        nameMaxLinesWithThumbnail ?? this.nameMaxLinesWithThumbnail,
    pullUp: pullUp ?? this.pullUp,
    pullUpWithThumbnail: pullUpWithThumbnail ?? this.pullUpWithThumbnail,
    trimBelow: trimBelow ?? this.trimBelow,
    trimBelowWithThumbnail:
        trimBelowWithThumbnail ?? this.trimBelowWithThumbnail,
    timeGrowth: timeGrowth ?? this.timeGrowth,
    footerLineHeight: footerLineHeight ?? this.footerLineHeight,
    infoShowsExtension: infoShowsExtension ?? this.infoShowsExtension,
    tooltipWhenElided: tooltipWhenElided ?? this.tooltipWhenElided,
    mirrorsInRtl: mirrorsInRtl ?? this.mirrorsInRtl,
    text: text ?? this.text,
    thumbCorners: thumbCorners ?? this.thumbCorners,
    box: box ?? this.box,
    namesUnnamedByKind: namesUnnamedByKind ?? this.namesUnnamedByKind,
    reservesProgressWidth: reservesProgressWidth ?? this.reservesProgressWidth,
    reservesTimeWidth: reservesTimeWidth ?? this.reservesTimeWidth,
    audio: audio ?? this.audio,
    voice: voice ?? this.voice,
    round: round ?? this.round,
    transcript: transcript ?? this.transcript,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaFileStackPolicy &&
      other.width == width &&
      other.plain == plain &&
      other.thumbnail == thumbnail &&
      other.groupedPlain == groupedPlain &&
      other.groupedThumbnail == groupedThumbnail &&
      other.controlExtent == controlExtent &&
      other.nameMaxLines == nameMaxLines &&
      other.nameMaxLinesWithThumbnail == nameMaxLinesWithThumbnail &&
      other.pullUp == pullUp &&
      other.pullUpWithThumbnail == pullUpWithThumbnail &&
      other.trimBelow == trimBelow &&
      other.trimBelowWithThumbnail == trimBelowWithThumbnail &&
      other.timeGrowth == timeGrowth &&
      other.footerLineHeight == footerLineHeight &&
      other.infoShowsExtension == infoShowsExtension &&
      other.tooltipWhenElided == tooltipWhenElided &&
      other.mirrorsInRtl == mirrorsInRtl &&
      other.text == text &&
      other.thumbCorners == thumbCorners &&
      other.box == box &&
      other.namesUnnamedByKind == namesUnnamedByKind &&
      other.reservesProgressWidth == reservesProgressWidth &&
      other.reservesTimeWidth == reservesTimeWidth &&
      other.audio == audio &&
      other.voice == voice &&
      other.round == round &&
      other.transcript == transcript;

  @override
  int get hashCode => Object.hashAll([
    width,
    plain,
    thumbnail,
    groupedPlain,
    groupedThumbnail,
    controlExtent,
    nameMaxLines,
    nameMaxLinesWithThumbnail,
    pullUp,
    pullUpWithThumbnail,
    trimBelow,
    trimBelowWithThumbnail,
    timeGrowth,
    footerLineHeight,
    infoShowsExtension,
    tooltipWhenElided,
    mirrorsInRtl,
    text,
    thumbCorners,
    box,
    namesUnnamedByKind,
    reservesProgressWidth,
    reservesTimeWidth,
    audio,
    voice,
    round,
    transcript,
  ]);
}
