import 'dart:ui' show FontWeight;

import 'package:flutter/foundation.dart';

/// What a message with reactions is, which decides where its **reaction
/// chips** go. An album is [caption] or [media]: its chips are the whole
/// message's, one row under it.
enum ReactionMessageKind {
  /// Text, or a link preview.
  text,

  /// Media with a caption.
  caption,

  /// Media without a caption.
  media,

  /// A lone sticker, or media that has no bubble.
  sticker,

  /// Nothing but emoji, drawn large without a bubble.
  emojiOnly,
}

/// The measures of one family's **reaction chips**.
@immutable
final class ReactionChipMetrics {
  /// Chip measures.
  const ReactionChipMetrics({
    required this.height,
    required this.start,
    required this.end,
    required this.box,
    required this.picture,
    required this.customPicture,
    required this.customCorner,
    required this.pictureGap,
    required this.customPictureGap,
    required this.countShift,
    required this.customCountShift,
    required this.minCountSlot,
    required this.countFontSize,
    required this.countFontWeight,
    required this.countLift,
    required this.personLead,
    required this.personSize,
    required this.personStep,
    required this.personTrail,
    required this.personRing,
    required this.gap,
    required this.timeGap,
    required this.ownTimeLine,
    required this.bubbleShift,
    required this.perLine,
    required this.textGap,
    required this.mediaGap,
    required this.outsideGap,
  });

  /// A phone's.
  static const ReactionChipMetrics phone = ReactionChipMetrics(
    height: 26,
    start: 8,
    end: 8,
    box: 20,
    picture: 20,
    customPicture: 24,
    customCorner: 6,
    pictureGap: 4,
    customPictureGap: 6,
    countShift: -2,
    customCountShift: -1,
    minCountSlot: 12,
    countFontSize: 12,
    countFontWeight: FontWeight.w500,
    countLift: 0.5,
    personLead: 4,
    personSize: 20,
    personStep: 16,
    personTrail: 3,
    personRing: 1.67,
    gap: 4,
    timeGap: 10,
    ownTimeLine: 14,
    bubbleShift: 2,
    perLine: null,
    textGap: 5,
    mediaGap: 12,
    outsideGap: 8,
  );

  /// A desktop's.
  static const ReactionChipMetrics desktop = ReactionChipMetrics(
    height: 22,
    start: 5,
    end: 7,
    box: 18,
    picture: 32,
    customPicture: 20,
    customCorner: 0,
    pictureGap: 3,
    customPictureGap: 3,
    countShift: 0,
    customCountShift: 0,
    minCountSlot: 0,
    countFontSize: 13,
    countFontWeight: FontWeight.w600,
    countLift: 0,
    personLead: 1,
    personSize: 20,
    personStep: 13,
    personTrail: 1,
    personRing: 1,
    gap: 4,
    timeGap: 4,
    ownTimeLine: 0,
    bubbleShift: 3,
    perLine: 5,
    textGap: 5,
    mediaGap: 5,
    outsideGap: 5,
  );

  /// A chip's height; its corners are half of it.
  final double height;

  /// The room before the picture's box.
  final double start;

  /// The room after the count.
  final double end;

  /// The square the picture is centred on, which the chip's width counts.
  final double box;

  /// The side of a set emoji's picture, whose content has a margin of its
  /// own: it may be larger than the chip. A glyph has none and is drawn as
  /// large as the [box].
  final double picture;

  /// The side of a custom emoji's picture.
  final double customPicture;

  /// The corners of a custom emoji's picture.
  final double customCorner;

  /// The gap between the box and what follows it.
  final double pictureGap;

  /// The same gap in a custom emoji's chip.
  final double customPictureGap;

  /// How far the count's slot starts after that gap.
  final double countShift;

  /// The same in a custom emoji's chip.
  final double customCountShift;

  /// The narrowest slot a count is centred in. The chip's width counts the
  /// digits alone.
  final double minCountSlot;

  /// The count's font size, bold on a phone and half bold on a desktop.
  final double countFontSize;

  /// The count's weight.
  final FontWeight countFontWeight;

  /// How far above the chip's middle the count is centred.
  final double countLift;

  /// How far the first person's picture is after the box.
  final double personLead;

  /// A person's picture.
  final double personSize;

  /// From one person's picture to the next, which is drawn under it.
  final double personStep;

  /// The room after the last person's picture.
  final double personTrail;

  /// The gap cut out around a person's picture over the next one.
  final double personRing;

  /// The gap between two chips, and between two lines.
  final double gap;

  /// The least gap between the last chip and the message's time.
  final double timeGap;

  /// The height a line of the time alone adds, at least.
  final double ownTimeLine;

  /// How far before the text a row in a bubble starts.
  final double bubbleShift;

  /// How many chips a line aims for where the row may choose its width;
  /// null fills the width.
  final int? perLine;

  /// The space between a text, or a link preview, and the row. It counts
  /// from the body's last line box, whose own leading is above the row too: a
  /// phone's 5 under a line 1.35 of its font tall is 6.5 under a plain one.
  final double textGap;

  /// The space between media, or its caption, and the row.
  final double mediaGap;

  /// The space between a message without a bubble and the row.
  final double outsideGap;

  /// These measures with the given ones replaced; [perLine] stays.
  ReactionChipMetrics copyWith({
    double? height,
    double? start,
    double? end,
    double? box,
    double? picture,
    double? customPicture,
    double? customCorner,
    double? pictureGap,
    double? customPictureGap,
    double? countShift,
    double? customCountShift,
    double? minCountSlot,
    double? countFontSize,
    FontWeight? countFontWeight,
    double? countLift,
    double? personLead,
    double? personSize,
    double? personStep,
    double? personTrail,
    double? personRing,
    double? gap,
    double? timeGap,
    double? ownTimeLine,
    double? bubbleShift,
    double? textGap,
    double? mediaGap,
    double? outsideGap,
  }) => ReactionChipMetrics(
    height: height ?? this.height,
    start: start ?? this.start,
    end: end ?? this.end,
    box: box ?? this.box,
    picture: picture ?? this.picture,
    customPicture: customPicture ?? this.customPicture,
    customCorner: customCorner ?? this.customCorner,
    pictureGap: pictureGap ?? this.pictureGap,
    customPictureGap: customPictureGap ?? this.customPictureGap,
    countShift: countShift ?? this.countShift,
    customCountShift: customCountShift ?? this.customCountShift,
    minCountSlot: minCountSlot ?? this.minCountSlot,
    countFontSize: countFontSize ?? this.countFontSize,
    countFontWeight: countFontWeight ?? this.countFontWeight,
    countLift: countLift ?? this.countLift,
    personLead: personLead ?? this.personLead,
    personSize: personSize ?? this.personSize,
    personStep: personStep ?? this.personStep,
    personTrail: personTrail ?? this.personTrail,
    personRing: personRing ?? this.personRing,
    gap: gap ?? this.gap,
    timeGap: timeGap ?? this.timeGap,
    ownTimeLine: ownTimeLine ?? this.ownTimeLine,
    bubbleShift: bubbleShift ?? this.bubbleShift,
    textGap: textGap ?? this.textGap,
    mediaGap: mediaGap ?? this.mediaGap,
    outsideGap: outsideGap ?? this.outsideGap,
    perLine: perLine,
  );

  List<Object?> get _all => [
    height,
    start,
    end,
    box,
    picture,
    customPicture,
    customCorner,
    pictureGap,
    customPictureGap,
    countShift,
    customCountShift,
    minCountSlot,
    countFontSize,
    countFontWeight,
    countLift,
    personLead,
    personSize,
    personStep,
    personTrail,
    personRing,
    gap,
    timeGap,
    ownTimeLine,
    bubbleShift,
    perLine,
    textGap,
    mediaGap,
    outsideGap,
  ];

  @override
  bool operator ==(Object other) =>
      other is ReactionChipMetrics && listEquals(other._all, _all);

  @override
  int get hashCode => Object.hashAll(_all);
}

/// How one family of platforms draws a message's **reaction chips**: which
/// people come first, how a count is shortened, where the row goes, the
/// [metrics], and whether a change moves.
///
/// | | [ReactionChipPolicy.mobile] | [ReactionChipPolicy.desktop] |
/// | --- | --- | --- |
/// | A direct chat's two pictures | the user, the peer | the peer, the user |
/// | A count is short from | 1000 | 10 000, the exact one in a tooltip |
/// | Text, media with a caption | in the bubble | in the bubble |
/// | Media without a caption | in the bubble | under it |
/// | A sticker, emoji alone | under it | under it |
/// | A change | animated | at once |
/// | A chip a picture flies to | there, without its picture | grows, or is chosen, with the way |
@immutable
sealed class ReactionChipPolicy {
  const ReactionChipPolicy._({required this.metrics});

  /// Phones and tablets.
  const factory ReactionChipPolicy.mobile({ReactionChipMetrics metrics}) =
      ReactionChipPolicy$Mobile;

  /// Desktops, and a wide web window with a mouse.
  const factory ReactionChipPolicy.desktop({ReactionChipMetrics metrics}) =
      ReactionChipPolicy$Desktop;

  /// The policy of [platform]; on the web ([isWeb]) the browser's system
  /// says nothing, and the window decides: a [compactWidth] or [touch] one
  /// is a phone's.
  factory ReactionChipPolicy.forPlatform({
    required bool compactWidth,
    required bool touch,
    TargetPlatform? platform,
    bool isWeb = kIsWeb,
  }) {
    if (isWeb) {
      return compactWidth || touch
          ? const ReactionChipPolicy.mobile()
          : const ReactionChipPolicy.desktop();
    }
    return switch (platform ?? defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => const ReactionChipPolicy.mobile(),
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => const ReactionChipPolicy.desktop(),
    };
  }

  /// The measures: the family's own, or a host's in their place.
  final ReactionChipMetrics metrics;

  /// Whether the user's picture comes before the peer's in a direct chat.
  bool get ownPictureFirst;

  /// The least count that is shortened.
  int get shortFrom;

  /// Whether a hovered chip with a shortened count shows the exact one.
  bool get showsExactCount;

  /// Whether chips move, scale and blend when they change; otherwise a
  /// change is one frame.
  bool get animates;

  /// Whether a chip changes with the picture on its way to it: a new one's
  /// pill grows with the way, and one that was there is chosen at the
  /// landing. Otherwise only the picture waits.
  bool get followsFlight;

  /// Whether the row of a message of [kind] is in its bubble, in the
  /// bubble's colours, rather than under the message, over the wallpaper.
  bool inBubble(ReactionMessageKind kind);

  /// The space between the message and the row.
  double gapAbove(ReactionMessageKind kind) => switch (kind) {
    ReactionMessageKind.text => metrics.textGap,
    ReactionMessageKind.caption ||
    ReactionMessageKind.media => metrics.mediaGap,
    ReactionMessageKind.sticker ||
    ReactionMessageKind.emojiOnly => metrics.outsideGap,
  };

  /// Whether [count] is shortened.
  bool shortens(int count) => count >= shortFrom;

  /// The text of [count], shortened to thousands, millions or billions with
  /// one decimal, cut, not rounded: a chip never says more than there are.
  String countText(int count) {
    if (!shortens(count)) return '$count';
    final (unit, sign) = switch (count) {
      >= 1000000000 => (1000000000, 'B'),
      >= 1000000 => (1000000, 'M'),
      _ => (1000, 'K'),
    };
    final tenths = count * 10 ~/ unit;
    return tenths % 10 == 0
        ? '${tenths ~/ 10}$sign'
        : '${tenths ~/ 10}.${tenths % 10}$sign';
  }
}

/// Phones and tablets.
final class ReactionChipPolicy$Mobile extends ReactionChipPolicy {
  /// Phones and tablets.
  const ReactionChipPolicy$Mobile({super.metrics = ReactionChipMetrics.phone})
    : super._();

  @override
  bool get ownPictureFirst => true;

  @override
  int get shortFrom => 1000;

  @override
  bool get showsExactCount => false;

  @override
  bool get animates => true;

  @override
  bool get followsFlight => false;

  @override
  bool inBubble(ReactionMessageKind kind) => switch (kind) {
    ReactionMessageKind.text ||
    ReactionMessageKind.caption ||
    ReactionMessageKind.media => true,
    ReactionMessageKind.sticker || ReactionMessageKind.emojiOnly => false,
  };

  @override
  bool operator ==(Object other) =>
      other is ReactionChipPolicy$Mobile && other.metrics == metrics;

  @override
  int get hashCode => Object.hash(ReactionChipPolicy$Mobile, metrics);
}

/// Desktops, and a wide web window with a mouse.
final class ReactionChipPolicy$Desktop extends ReactionChipPolicy {
  /// Desktops.
  const ReactionChipPolicy$Desktop({
    super.metrics = ReactionChipMetrics.desktop,
  }) : super._();

  @override
  bool get ownPictureFirst => false;

  @override
  int get shortFrom => 10000;

  @override
  bool get showsExactCount => true;

  @override
  bool get animates => false;

  @override
  bool get followsFlight => true;

  @override
  bool inBubble(ReactionMessageKind kind) => switch (kind) {
    ReactionMessageKind.text || ReactionMessageKind.caption => true,
    ReactionMessageKind.media ||
    ReactionMessageKind.sticker ||
    ReactionMessageKind.emojiOnly => false,
  };

  @override
  bool operator ==(Object other) =>
      other is ReactionChipPolicy$Desktop && other.metrics == metrics;

  @override
  int get hashCode => Object.hash(ReactionChipPolicy$Desktop, metrics);
}
