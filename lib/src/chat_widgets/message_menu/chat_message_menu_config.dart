import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_item.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_picker.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_presentation.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_slots.dart';
import 'package:chat_scroll_view/src/chat_widgets/message_menu/chat_message_menu_strip_layout.dart';
import 'package:content_model/content_model.dart' show Reaction;
import 'package:flutter/material.dart';

/// Snapshot used to present a message menu session.
@immutable
final class ChatMessageMenuPresentConfig {
  /// Creates a present config.
  const ChatMessageMenuPresentConfig({
    required this.messageRect,
    required this.items,
    required this.reactions,
    required this.keyboardHeight,
    required this.screenSize,
    required this.presentation,
    this.tapGlobal,
    this.surfaceRect,
    this.surfaceShape,
    this.visibleRect,
    this.safePadding = EdgeInsets.zero,
    this.presence,
    this.isPresent,
    this.itemBuilder,
    this.reactionBuilder,
    this.menuBuilder,
    this.transitionBuilder,
    this.surfaceBuilder,
    this.chosenReactions = const {},
    this.expandBuilder,
    this.pickerBuilder,
    this.stripLayout,
    this.rootBuilder,
  }) : assert(
         pickerBuilder == null || expandBuilder != null,
         'a strip that opens a picker needs its control',
       );

  /// Captured slot rect in overlay coordinates.
  final Rect messageRect;

  /// Action rows.
  final List<ChatMessageMenuItem> items;

  /// The strip's reactions. Empty omits the strip.
  final List<Reaction> reactions;

  /// IME height ([MediaQuery.viewInsets.bottom]) at session start.
  final double keyboardHeight;

  /// Logical screen size at session start.
  final Size screenSize;

  /// Optional tap anchor.
  final Offset? tapGlobal;

  /// Message surface rect in overlay coordinates. When set, the sheet scrim
  /// hole frames it instead of [messageRect].
  final Rect? surfaceRect;

  /// Outline of [surfaceRect]. Ignored without [surfaceRect].
  final ShapeBorder? surfaceShape;

  /// Region where the message is visible, in overlay coordinates. The sheet
  /// scrim hole is clipped to it.
  final Rect? visibleRect;

  /// System safe insets (status / nav). Do not include the IME.
  final EdgeInsets safePadding;

  /// Resolved **message menu presentation** for this session.
  ///
  /// Always set by [ChatMessageMenu.show] after resolving [presentation] /
  /// [selectionPolicy] / [ChatSelectionPolicy.forPlatform]. Direct
  /// construction must pass the intended chrome — there is no silent
  /// sheet default here.
  final ChatMessageMenuPresentation presentation;

  /// Optional presence listenable. No signal = no watch.
  final Listenable? presence;

  /// Returns whether the captured message is still present.
  final bool Function()? isPresent;

  /// Optional custom action row. Null uses the package row.
  final ChatMessageMenuItemBuilder? itemBuilder;

  /// Optional custom reaction slot. Null uses the package slot.
  final ChatMessageMenuReactionBuilder? reactionBuilder;

  /// Optional custom chrome column. Null uses the package column.
  ///
  /// Presentation chrome (scrim vs transparent dismiss), placement, back,
  /// and presence stay package-owned. Reuse
  /// [ChatMessageMenuSlots.actionList] / [ChatMessageMenuSlots.reactionStrip]
  /// to keep the defaults.
  final ChatMessageMenuBuilder? menuBuilder;

  /// Optional enter / leave motion. Null uses
  /// `ChatMessageMenuDefaultTransition`.
  final ChatMessageMenuTransitionBuilder? transitionBuilder;

  /// Optional surface of the action card. Null uses the package card.
  final ChatMessageMenuSurfaceBuilder? surfaceBuilder;

  /// The user's own of [reactions].
  final Set<Reaction> chosenReactions;

  /// The control that expands the strip; needed with a [pickerBuilder].
  final ChatMessageMenuExpandBuilder? expandBuilder;

  /// The full picker. Null for a strip that does not expand.
  final ChatMessageMenuPickerBuilder? pickerBuilder;

  /// The strip's measures. Null uses the presentation's own.
  final ChatMessageMenuStripLayout? stripLayout;

  /// Optional layer around the whole session: the scrim, the menu and the
  /// picker. A host's own feedback over all of them goes there.
  final Widget Function(BuildContext context, Widget session)? rootBuilder;
}
