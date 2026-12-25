import 'dart:math' as math;

import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_presentation.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_pull.dart';
import 'package:flutter/widgets.dart';

/// The measures of the reaction strip above a message menu, and how it sits
/// against the action card.
///
/// | | Sheet | Popup |
/// | --- | --- | --- |
/// | slot | 36 × 48 | 32 × 32 |
/// | picture | 29 | 26 |
/// | press feedback, a circle of radius | 17 | 16 |
/// | the control's | 14 | 16 |
/// | before the first slot and after the last | 8 | 7 |
/// | between slots | 2, 0 beside a control | 0 |
/// | height | 48 | 40 |
/// | past the card, start / end | 24 / 40 | 21 / 39 |
/// | above the card | 10 | 9 |
/// | a slot under the pointer | as it is | grows to 1.24 |
/// | the control on a strip that expands | on a disc of 30 | bare |
/// | slots | come in one after another | are there at once |
///
/// These are the defaults: a host gives its own to `ChatMessageMenu.show`.
///
/// A strip that [expanding] is laid out for ends in the control that opens the
/// full picker. A phone's then has slots without room between them.
sealed class ChatMessageMenuStripLayout {
  const ChatMessageMenuStripLayout._({
    required this.slot,
    required this.picture,
    required this.padding,
    required this.spacing,
    required this.gap,
    required this.cardInsets,
    required this.chosenScale,
    required this.hoverScale,
    required this.pressRadius,
    required this.controlPressRadius,
    required this.controlDisc,
  });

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
  final double chosenScale;

  /// Whether the strip takes the menu's width; otherwise it is as wide as its
  /// slots.
  bool get fillsMenu;

  /// The disc the control sits on, which grows as the strip is pulled; null
  /// for a bare control.
  final double? controlDisc;

  /// Whether the slots come in one after another.
  bool get hasSlotAppear;

  /// How the strip is pulled open; null for one that is not.
  ChatMessageMenuStripPull? get pull;

  /// A slot.
  final Size slot;

  /// The side of the picture in a slot: artwork that fills its box, so what
  /// is around it is the slot's.
  final double picture;

  /// The room between the strip's edge and its slots.
  final EdgeInsets padding;

  /// The room between two slots.
  final double spacing;

  /// The room between the strip and the action card under it.
  final double gap;

  /// How far the strip may reach past the action card on each side.
  final EdgeInsets cardInsets;

  /// The room the menu keeps before the strip.
  double get leadRoom;

  /// The size of a slot under the pointer, as a part of its own.
  final double hoverScale;

  /// The press feedback of a slot is a circle of this radius around its
  /// picture.
  final double pressRadius;

  /// The press feedback of the control is a circle of this radius.
  final double controlPressRadius;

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

  /// How much further from the menu's start an action card [card] wide sits
  /// than its [cardInsets] say, in a menu [menu] wide.
  double cardShift({required double card, required double menu});
}

/// A phone's strip.
final class ChatMessageMenuStripLayout$Sheet
    extends ChatMessageMenuStripLayout {
  /// The strip at the end of a phone's menu.
  const ChatMessageMenuStripLayout$Sheet({
    super.slot = const Size(36, 48),
    super.picture = 29,
    super.padding = const EdgeInsets.symmetric(horizontal: 8),
    super.spacing = 2,
    super.gap = 10,
    super.cardInsets = const EdgeInsets.only(left: 24, right: 40),
    super.chosenScale = 0.76,
    super.pressRadius = 17,
    super.controlPressRadius = 14,
    super.controlDisc = 30,
    this.pull = const ChatMessageMenuStripPull(),
    this.mostShown = 7,
    this.shownPitch = 34,
    this.controlPadding = const EdgeInsets.symmetric(horizontal: 8),
    this.controlSpacing = 0,
    this.controlLeadRoom = 12,
    this.cardShiftPart = 0.25,
    this.leastOverhang = 44,
  }) : _expands = false,
       super._(hoverScale: 1);

  ChatMessageMenuStripLayout$Sheet._expanding(
    ChatMessageMenuStripLayout$Sheet of,
  ) : pull = of.pull,
      mostShown = of.mostShown,
      shownPitch = of.shownPitch,
      controlPadding = of.controlPadding,
      controlSpacing = of.controlSpacing,
      controlLeadRoom = of.controlLeadRoom,
      cardShiftPart = of.cardShiftPart,
      leastOverhang = of.leastOverhang,
      _expands = true,
      super._(
        slot: of.slot,
        picture: of.picture,
        padding: of.controlPadding,
        spacing: of.controlSpacing,
        gap: of.gap,
        cardInsets: of.cardInsets,
        chosenScale: of.chosenScale,
        hoverScale: of.hoverScale,
        pressRadius: of.pressRadius,
        controlPressRadius: of.controlPressRadius,
        controlDisc: of.controlDisc,
      );

  final bool _expands;

  @override
  final ChatMessageMenuStripPull pull;

  /// The most reactions beside the control.
  final int mostShown;

  /// How much of the screen's width each reaction beside the control counts
  /// for, after the control's slot.
  final double shownPitch;

  /// [padding] of a strip that ends in the control.
  final EdgeInsets controlPadding;

  /// [spacing] of a strip that ends in the control.
  final double controlSpacing;

  /// [leadRoom] of a strip that ends in the control.
  final double controlLeadRoom;

  /// The part of the menu's room beside its card that is put before the card
  /// under a strip that ends in the control.
  final double cardShiftPart;

  /// How far such a strip reaches past the card's end at the least; a card
  /// that would leave less is not moved.
  final double leastOverhang;

  @override
  ChatMessageMenuStripLayout get expanding =>
      _expands ? this : ChatMessageMenuStripLayout$Sheet._expanding(this);

  @override
  int shownBesideControl(int count, {required double width}) =>
      math.min(count, ((width - slot.width) ~/ shownPitch).clamp(1, mostShown));

  @override
  bool get fillsMenu => false;

  @override
  bool get hasSlotAppear => true;

  @override
  double get leadRoom => _expands ? controlLeadRoom : 0;

  @override
  double cardShift({required double card, required double menu}) {
    // Only where the strip, not the card, is what makes the menu wide.
    if (!_expands || card + cardInsets.horizontal >= menu) return 0;
    final shift = (menu + _boxEnd - card) * cardShiftPart;
    final overhang = menu - cardInsets.left - shift - card;
    return overhang < leastOverhang ? 0 : shift;
  }

  // The menu's box ends this far past the strip.
  static const double _boxEnd = 4;
}

/// A pointer menu's strip.
final class ChatMessageMenuStripLayout$Popup
    extends ChatMessageMenuStripLayout {
  /// The strip over a pointer menu's card.
  const ChatMessageMenuStripLayout$Popup({
    super.slot = const Size.square(32),
    super.picture = 26,
    super.padding = const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    super.spacing = 0,
    super.gap = 9,
    super.cardInsets = const EdgeInsets.only(left: 21, right: 39),
    super.hoverScale = 1.24,
    super.pressRadius = 16,
    super.controlPressRadius = 16,
    this.shownAtRest = 7,
  }) : super._(chosenScale: 1, controlDisc: null);

  /// The most slots the strip asks room for; the rest are scrolled to, or in
  /// the picker.
  final int shownAtRest;

  @override
  ChatMessageMenuStripLayout get expanding => this;

  @override
  int shownBesideControl(int count, {required double width}) => math.min(
    count,
    math.max(1, (width - padding.horizontal) ~/ slot.width - 1),
  );

  @override
  bool get fillsMenu => true;

  @override
  bool get hasSlotAppear => false;

  @override
  ChatMessageMenuStripPull? get pull => null;

  @override
  double get leadRoom => 0;

  @override
  double cardShift({required double card, required double menu}) => 0;
}
