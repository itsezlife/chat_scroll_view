import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// How much a text scale grew a row's title and preview lines, in logical
/// pixels.
typedef ChatListLineGrowth = ({double title, double preview});

/// The geometry, type and parts of a chat list row: one cell, whose
/// variants (the main list, a picker, search results) are presets of this
/// value.
///
/// Sizes are logical pixels at a text scale of 1. Text scaling grows the
/// row by what the title and preview lines grow ([growthFor]); the avatar
/// and the badges keep their size.
///
/// | Preset | Drafts | Badges | Delivery marks | Separator |
/// | --- | --- | --- | --- | --- |
/// | [$Android] (the main list, the archive, a picker) | yes | yes | yes | no |
/// | [$AndroidSearch] (a found chat or message) | no | no | no | after the text start |
@immutable
final class ChatListCellStyle {
  /// A row of the given look.
  const ChatListCellStyle({
    this.extent = 71,
    this.avatarSize = 52,
    this.avatarStart = 11,
    this.textStart = 76,
    this.titleTop = 14,
    this.previewTop = 39,
    this.badgeTop = 38,
    this.endInset = 15,
    this.badgeEndInset = 15.666,
    this.previewEndInset = 4,
    this.titleSize = 16,
    this.previewSize = 15,
    this.dateSize = 12,
    this.badgeTextSize = 13,
    this.avatarTextSize = 18,
    this.badgeHeight = 20.666,
    this.badgePadding = 6.333,
    this.badgeMinTextWidth = 8,
    this.badgeGap = 4.334,
    this.separatorStart = 72,
    this.separator = false,
    this.drafts = true,
    this.badges = true,
    this.deliveryMarks = true,
    this.pinnedMark = true,
  });

  /// The main list's row and the archive's. A list the user picks a chat
  /// from takes it too, its cell builder adding the pick's check.
  static const ChatListCellStyle $Android = ChatListCellStyle();

  /// A row of search results: the found text in place of drafts, no
  /// counters or marks, a separator under the text.
  static const ChatListCellStyle $AndroidSearch = ChatListCellStyle(
    separator: true,
    drafts: false,
    badges: false,
    deliveryMarks: false,
    pinnedMark: false,
  );

  /// The row's height, its separator line included.
  final double extent;

  /// The avatar's diameter.
  final double avatarSize;

  /// The avatar's distance from the start edge.
  final double avatarStart;

  /// Where the title and the preview start.
  final double textStart;

  /// The top of the title line.
  final double titleTop;

  /// The top of the preview line.
  final double previewTop;

  /// The top of the badges.
  final double badgeTop;

  /// The date's distance from the end edge.
  final double endInset;

  /// The last badge's distance from the end edge.
  final double badgeEndInset;

  /// The preview's distance from the end edge when no badge shows.
  final double previewEndInset;

  /// The title's font size.
  final double titleSize;

  /// The preview's font size.
  final double previewSize;

  /// The date's font size.
  final double dateSize;

  /// The badges' font size.
  final double badgeTextSize;

  /// The avatar placeholder's initials' font size.
  final double avatarTextSize;

  /// A badge's height; a badge is a pill of this height.
  final double badgeHeight;

  /// The padding each side of a badge's text.
  final double badgePadding;

  /// The narrowest a badge's text slot gets: one digit's badge is a circle.
  final double badgeMinTextWidth;

  /// The room between two badges.
  final double badgeGap;

  /// Where the separator line starts.
  final double separatorStart;

  /// Whether a separator line runs under the text.
  final bool separator;

  /// Whether a draft shows in the top message's place.
  final bool drafts;

  /// Whether the unread, mention and failed badges show.
  final bool badges;

  /// Whether the user's top message shows its delivery mark.
  final bool deliveryMarks;

  /// Whether a pinned chat marks its date with the pin.
  final bool pinnedMark;

  /// The title's style over [base] (the chrome's base text style).
  TextStyle titleStyle(TextStyle base, Color color) => base.copyWith(
    fontSize: titleSize,
    fontWeight: FontWeight.w500,
    color: color,
    height: 1.2,
  );

  /// The preview's style over [base].
  TextStyle previewStyle(TextStyle base, Color color) => base.copyWith(
    fontSize: previewSize,
    fontWeight: FontWeight.w400,
    color: color,
    height: 1.2,
  );

  /// The date's style over [base]; [bold] while a badge counts.
  TextStyle dateStyle(TextStyle base, Color color, {required bool bold}) =>
      base.copyWith(
        fontSize: dateSize,
        fontWeight: bold ? FontWeight.w500 : FontWeight.w400,
        color: color,
        height: 1.2,
      );

  /// How much taller the title and the preview lines are under [scaler]
  /// than at a scale of 1, measured in [base]'s face.
  ChatListLineGrowth growthFor(TextScaler scaler, TextStyle base) {
    double grow(TextStyle style) {
      double height(TextScaler s) {
        final painter = TextPainter(
          text: TextSpan(text: 'Hg', style: style),
          textDirection: TextDirection.ltr,
          textScaler: s,
          maxLines: 1,
        )..layout();
        final h = painter.height;
        painter.dispose();
        return h;
      }

      final grown = height(scaler) - height(TextScaler.noScaling);
      return grown < 0 ? 0 : grown;
    }

    const ink = Color(0xFF000000);
    return (
      title: grow(titleStyle(base, ink)),
      preview: grow(previewStyle(base, ink)),
    );
  }

  /// The row's height under a text scale that grew its lines by [growth].
  double extentWith(ChatListLineGrowth growth) =>
      extent + growth.title + growth.preview;

  /// A copy with the named fields replaced.
  ChatListCellStyle copyWith({
    double? extent,
    double? avatarSize,
    double? textStart,
    bool? separator,
    bool? drafts,
    bool? badges,
    bool? deliveryMarks,
    bool? pinnedMark,
  }) => ChatListCellStyle(
    extent: extent ?? this.extent,
    avatarSize: avatarSize ?? this.avatarSize,
    avatarStart: avatarStart,
    textStart: textStart ?? this.textStart,
    titleTop: titleTop,
    previewTop: previewTop,
    badgeTop: badgeTop,
    endInset: endInset,
    badgeEndInset: badgeEndInset,
    previewEndInset: previewEndInset,
    titleSize: titleSize,
    previewSize: previewSize,
    dateSize: dateSize,
    badgeTextSize: badgeTextSize,
    avatarTextSize: avatarTextSize,
    badgeHeight: badgeHeight,
    badgePadding: badgePadding,
    badgeMinTextWidth: badgeMinTextWidth,
    badgeGap: badgeGap,
    separatorStart: separatorStart,
    separator: separator ?? this.separator,
    drafts: drafts ?? this.drafts,
    badges: badges ?? this.badges,
    deliveryMarks: deliveryMarks ?? this.deliveryMarks,
    pinnedMark: pinnedMark ?? this.pinnedMark,
  );
}
