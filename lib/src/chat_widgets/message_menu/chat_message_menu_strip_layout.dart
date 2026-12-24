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
/// | the control on a strip that expands | on a disc | bare |
/// | slots | come in one after another | are there at once |
///
/// A strip that [expanding] is laid out for ends in the control that opens the
/// full picker. A phone's then has slots without room between them.
sealed class ChatMessageMenuStripLayout {
  const ChatMessageMenuStripLayout._();

  /// The strip of a menu shown as [presentation].
  factory ChatMessageMenuStripLayout.of(
    ChatMessageMenuPresentation presentation,
  ) => switch (presentation) {
    ChatMessageMenuPresentation.sheet => sheet,
    ChatMessageMenuPresentation.popup => popup,
  };

  /// A phone's: as wide as its slots, at the end of the menu.
  static const ChatMessageMenuStripLayout sheet =
      ChatMessageMenuStripLayout$Sheet();

  /// A pointer menu's: as wide as the menu with the room beside its card,
  /// and never narrower than its first slots.
  static const ChatMessageMenuStripLayout popup =
      ChatMessageMenuStripLayout$Popup();

  /// These measures for a strip that expands into the picker.
  ChatMessageMenuStripLayout get expanding;

  /// How many of [count] reactions show beside the control of a strip that
  /// expands: on a phone 1 to 7 by the screen's [width], for a pointer as many
  /// as fit in the strip's own.
  int shownBesideControl(int count, {required double width});

  /// The size of the picture of a reaction the user has set, as a part of its
  /// own: a phone marks it with a disc; 1 for no mark.
  double get chosenScale;

  /// Whether the strip takes the menu's width; otherwise it is as wide as its
  /// slots.
  bool get fillsMenu;

  /// Whether the control sits on a disc, which grows as the strip is pulled.
  bool get hasControlDisc;

  /// Whether the slots come in one after another.
  bool get hasSlotAppear;

  /// A slot.
  Size get slot;

  /// The side of the picture in a slot.
  double get picture;

  /// The room between the strip's edge and its slots.
  EdgeInsets get padding;

  /// The room between two slots.
  double get spacing;

  /// The room between the strip and the action card under it.
  double get gap;

  /// How far the strip may reach past the action card on each side.
  EdgeInsets get cardInsets;

  /// The size of a slot under the pointer, as a part of its own.
  double get hoverScale;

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

/// A phone's strip.
final class ChatMessageMenuStripLayout$Sheet
    extends ChatMessageMenuStripLayout {
  /// The strip at the end of a phone's menu.
  const ChatMessageMenuStripLayout$Sheet() : _expands = false, super._();

  const ChatMessageMenuStripLayout$Sheet._expanding()
    : _expands = true,
      super._();

  final bool _expands;

  @override
  ChatMessageMenuStripLayout get expanding =>
      const ChatMessageMenuStripLayout$Sheet._expanding();

  @override
  int shownBesideControl(int count, {required double width}) =>
      math.min(count, ((width - 36) ~/ 34).clamp(1, 7));

  @override
  double get chosenScale => 0.76;

  @override
  bool get fillsMenu => false;

  @override
  bool get hasControlDisc => true;

  @override
  bool get hasSlotAppear => true;

  @override
  Size get slot => const Size(36, 48);

  @override
  double get picture => 34;

  @override
  EdgeInsets get padding => EdgeInsets.symmetric(horizontal: _expands ? 2 : 8);

  @override
  double get spacing => _expands ? 0 : 2;

  @override
  double get gap => 12;

  @override
  EdgeInsets get cardInsets => const EdgeInsets.only(left: 24, right: 48);

  @override
  double get hoverScale => 1;
}

/// A pointer menu's strip.
final class ChatMessageMenuStripLayout$Popup
    extends ChatMessageMenuStripLayout {
  /// The strip over a pointer menu's card.
  const ChatMessageMenuStripLayout$Popup() : super._();

  /// The most slots the strip asks room for; the rest are scrolled to, or in
  /// the picker.
  int get shownAtRest => 7;

  @override
  ChatMessageMenuStripLayout get expanding => this;

  @override
  int shownBesideControl(int count, {required double width}) => math.min(
    count,
    math.max(1, (width - padding.horizontal) ~/ slot.width - 1),
  );

  @override
  double get chosenScale => 1;

  @override
  bool get fillsMenu => true;

  @override
  bool get hasControlDisc => false;

  @override
  bool get hasSlotAppear => false;

  @override
  Size get slot => const Size.square(32);

  @override
  double get picture => 26;

  @override
  EdgeInsets get padding =>
      const EdgeInsets.symmetric(horizontal: 7, vertical: 4);

  @override
  double get spacing => 0;

  @override
  double get gap => 9;

  @override
  EdgeInsets get cardInsets => const EdgeInsets.only(left: 21, right: 39);

  @override
  double get hoverScale => 1.24;
}
