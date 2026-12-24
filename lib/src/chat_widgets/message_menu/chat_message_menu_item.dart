import 'package:content_model/content_model.dart' show PickSource, Reaction;
import 'package:flutter/widgets.dart';

/// One host-defined row in a message menu.
@immutable
sealed class ChatMessageMenuItem {
  /// An action row. Same unnamed constructor as before.
  const factory ChatMessageMenuItem({
    required String id,
    required String label,
    required IconData icon,
    bool enabled,
    bool isDestructive,
  }) = ChatMessageMenuAction;

  const ChatMessageMenuItem._();

  /// A 1px separator. Insert explicitly — not implied by [isDestructive].
  const factory ChatMessageMenuItem.divider() = ChatMessageMenuDivider;

  /// An arbitrary row. Use for chrome the package does not model.
  const factory ChatMessageMenuItem.custom({required WidgetBuilder builder}) =
      ChatMessageMenuCustom;

  /// An arbitrary row that chooses [id]: [builder] gets the callback that
  /// completes the session with [ChatMessageMenuResult.item] of [id].
  const factory ChatMessageMenuItem.entry({
    required String id,
    required ChatMessageMenuEntryBuilder builder,
  }) = ChatMessageMenuEntry;

  /// A host-built [row] that opens a [page] in the card in place of the
  /// rows, over [duration]. The reaction strip goes while the page is
  /// shown.
  ///
  /// A back, Escape or a swipe toward the page's end returns to the rows
  /// before anything closes the menu; the page draws a way back of its own.
  const factory ChatMessageMenuItem.page({
    required ChatMessageMenuPageRowBuilder row,
    required ChatMessageMenuPageBuilder page,
    Duration duration,
  }) = ChatMessageMenuPageItem;
}

/// Builds the row of a [ChatMessageMenuPageItem]; [open] opens its page.
typedef ChatMessageMenuPageRowBuilder =
    Widget Function(BuildContext context, VoidCallback open);

/// Builds the page of a [ChatMessageMenuPageItem]. It reports its intrinsic
/// width and its height (a `SizedBox` around a list), and takes less height
/// where the screen has less.
typedef ChatMessageMenuPageBuilder =
    Widget Function(BuildContext context, ChatMessageMenuPageHandle page);

/// What a page may ask of the menu it is in.
abstract interface class ChatMessageMenuPageHandle {
  /// Returns to the menu's rows.
  void back();

  /// Closes the menu, nothing chosen.
  void close();
}

/// Builds a [ChatMessageMenuEntry]; [onSelect] chooses it.
typedef ChatMessageMenuEntryBuilder =
    Widget Function(BuildContext context, VoidCallback onSelect);

/// Tappable action row.
@immutable
final class ChatMessageMenuAction extends ChatMessageMenuItem {
  /// Creates an action row.
  const ChatMessageMenuAction({
    required this.id,
    required this.label,
    required this.icon,
    this.enabled = true,
    this.isDestructive = false,
  }) : super._();

  /// Stable id returned on [ChatMessageMenuResult.item].
  final String id;

  /// Visible row label.
  final String label;

  /// Leading icon.
  final IconData icon;

  /// Whether the row accepts taps.
  final bool enabled;

  /// Uses error coloring (for example Delete).
  final bool isDestructive;
}

/// Horizontal rule between rows.
@immutable
final class ChatMessageMenuDivider extends ChatMessageMenuItem {
  /// Creates a divider row.
  const ChatMessageMenuDivider() : super._();
}

/// Host-built row.
@immutable
final class ChatMessageMenuCustom extends ChatMessageMenuItem {
  /// Creates a custom row.
  const ChatMessageMenuCustom({required this.builder}) : super._();

  /// Builds the row in the action card.
  final WidgetBuilder builder;
}

/// Host-built row that chooses an id.
@immutable
final class ChatMessageMenuEntry extends ChatMessageMenuItem {
  /// Creates an entry row.
  const ChatMessageMenuEntry({required this.id, required this.builder})
    : super._();

  /// Stable id returned on [ChatMessageMenuResult.item].
  final String id;

  /// Builds the row in the action card.
  final ChatMessageMenuEntryBuilder builder;
}

/// Host-built row that opens a page.
@immutable
final class ChatMessageMenuPageItem extends ChatMessageMenuItem {
  /// Creates a page row.
  const ChatMessageMenuPageItem({
    required this.row,
    required this.page,
    this.duration = const Duration(milliseconds: 300),
  }) : super._();

  /// Builds the row in the action card.
  final ChatMessageMenuPageRowBuilder row;

  /// Builds the page.
  final ChatMessageMenuPageBuilder page;

  /// How long the page turns; zero turns it at once.
  final Duration duration;
}

/// Outcome of [ChatMessageMenu.show].
///
/// Dismiss and presence abort complete with `null` instead of a result.
@immutable
sealed class ChatMessageMenuResult {
  const ChatMessageMenuResult();

  /// An action row was chosen.
  const factory ChatMessageMenuResult.item(String itemId) =
      ChatMessageMenuItemResult;

  /// A reaction was chosen, its slot at [slot] on the screen; from the full
  /// picker, its picture at [picture] and found by [source].
  const factory ChatMessageMenuResult.reaction(
    Reaction reaction, {
    required Rect slot,
    Rect? picture,
    PickSource source,
  }) = ChatMessageMenuReactionResult;
}

/// An action row was chosen.
@immutable
final class ChatMessageMenuItemResult extends ChatMessageMenuResult {
  /// Creates an item result.
  const ChatMessageMenuItemResult(this.itemId);

  /// Selected action id.
  final String itemId;

  @override
  bool operator ==(Object other) =>
      other is ChatMessageMenuItemResult && other.itemId == itemId;

  @override
  int get hashCode => itemId.hashCode;
}

/// A reaction was chosen.
@immutable
final class ChatMessageMenuReactionResult extends ChatMessageMenuResult {
  /// Creates a reaction result.
  const ChatMessageMenuReactionResult(
    this.reaction, {
    required this.slot,
    this.picture,
    this.source = PickSource.collection,
  });

  /// The chosen reaction.
  final Reaction reaction;

  /// Where the chosen slot was, in global coordinates, as it was pressed:
  /// what the reaction can fly from once the menu has gone.
  final Rect slot;

  /// Where the reaction's picture was, when it was chosen in the full picker;
  /// null for a slot of the strip, whose layout says where its picture is.
  final Rect? picture;

  /// How the reaction was found: what a store of recents asks.
  final PickSource source;

  @override
  bool operator ==(Object other) =>
      other is ChatMessageMenuReactionResult &&
      other.reaction == reaction &&
      other.slot == slot &&
      other.picture == picture &&
      other.source == source;

  @override
  int get hashCode => Object.hash(reaction, slot, picture, source);
}
