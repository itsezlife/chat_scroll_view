import 'dart:math' as math;

import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_presentation.dart';
import 'package:flutter/widgets.dart';

/// The measures of the reaction strip above a message menu, and how it sits
/// against the action card.
///
/// | | Sheet | Popup |
/// | --- | --- | --- |
/// | slot | 36 × 48 | 32 × 32 |
/// | picture | 34 | 26 |
/// | between slots | 2 | 0 |
/// | height | 48 | 40 |
/// | past the card, start / end | 24 / 48 | 21 / 39 |
/// | above the card | 12 | 9 |
/// | a slot under the pointer | as it is | grows to 1.24 |
///
/// A strip that [expanding] is laid out for ends in the control that opens the
/// full picker. A phone's then has slots without room between them.
@immutable
final class ChatMessageMenuStripLayout {
  const ChatMessageMenuStripLayout._({
    required this.slot,
    required this.picture,
    required this.padding,
    required this.spacing,
    required this.gap,
    required this.cardInsets,
    required this.hoverScale,
    required this.shownAtRest,
  });

  /// The strip of a menu shown as [presentation].
  factory ChatMessageMenuStripLayout.of(
    ChatMessageMenuPresentation presentation,
  ) => switch (presentation) {
    ChatMessageMenuPresentation.sheet => sheet,
    ChatMessageMenuPresentation.popup => popup,
  };

  /// A phone's: as wide as its slots, at the end of the menu.
  static const ChatMessageMenuStripLayout sheet = ChatMessageMenuStripLayout._(
    slot: Size(36, 48),
    picture: 34,
    padding: EdgeInsets.symmetric(horizontal: 8),
    spacing: 2,
    gap: 12,
    cardInsets: EdgeInsets.only(left: 24, right: 48),
    hoverScale: 1,
    shownAtRest: null,
  );

  /// A pointer menu's: as wide as the menu with the room beside its card,
  /// and never narrower than its first slots.
  static const ChatMessageMenuStripLayout popup = ChatMessageMenuStripLayout._(
    slot: Size.square(32),
    picture: 26,
    padding: EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    spacing: 0,
    gap: 9,
    cardInsets: EdgeInsets.only(left: 21, right: 39),
    hoverScale: 1.24,
    shownAtRest: 7,
  );

  static const ChatMessageMenuStripLayout _expandingSheet =
      ChatMessageMenuStripLayout._(
        slot: Size(36, 48),
        picture: 34,
        padding: EdgeInsets.symmetric(horizontal: 2),
        spacing: 0,
        gap: 12,
        cardInsets: EdgeInsets.only(left: 24, right: 48),
        hoverScale: 1,
        shownAtRest: null,
      );

  /// These measures for a strip that expands into the picker.
  ChatMessageMenuStripLayout get expanding =>
      shownAtRest == null ? _expandingSheet : this;

  /// How many of [count] reactions show beside the control of a strip that
  /// expands: on a phone 1 to 7 by the screen's [width], for a pointer as many
  /// as fit in the strip's own.
  int shownBesideControl(int count, {required double width}) => math.min(
    count,
    shownAtRest == null
        ? ((width - 36) ~/ 34).clamp(1, 7)
        : math.max(1, (width - padding.horizontal) ~/ slot.width - 1),
  );

  /// The size of the picture of a reaction the user has set, as a part of its
  /// own: a phone marks it with a disc; 1 for no mark.
  double get chosenScale => shownAtRest == null ? 0.76 : 1;

  /// A slot.
  final Size slot;

  /// The side of the picture in a slot.
  final double picture;

  /// The room between the strip's edge and its slots.
  final EdgeInsets padding;

  /// The room between two slots.
  final double spacing;

  /// The room between the strip and the action card under it.
  final double gap;

  /// How far the strip may reach past the action card on each side.
  final EdgeInsets cardInsets;

  /// The size of a slot under the pointer, as a part of its own.
  final double hoverScale;

  /// The most slots the strip asks room for, the rest scrolled to; null for
  /// all of them. Such a strip fills the menu's width.
  final int? shownAtRest;

  /// How long a slot takes to [hoverScale] and back.
  static const Duration hoverDuration = Duration(milliseconds: 200);

  /// The strip's height.
  double get height => slot.height + padding.vertical;

  /// The width of [count] slots with the strip's padding; 0 for none.
  double widthFor(int count) => count <= 0
      ? 0
      : count * slot.width + (count - 1) * spacing + padding.horizontal;

  /// Where the picture is in a slot at [slot], grown with it.
  Rect pictureIn(Rect slot) => Rect.fromCenter(
    center: slot.center,
    width: picture * slot.width / this.slot.width,
    height: picture * slot.width / this.slot.width,
  );
}
