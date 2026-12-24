import 'package:content_model/content_model.dart' show Reaction;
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

/// Outcome of [ChatMessageMenu.show].
///
/// Dismiss and presence abort complete with `null` instead of a result.
@immutable
sealed class ChatMessageMenuResult {
  const ChatMessageMenuResult();

  /// An action row was chosen.
  const factory ChatMessageMenuResult.item(String itemId) =
      ChatMessageMenuItemResult;

  /// A reaction was chosen from the strip, its slot at [slot] on the screen.
  const factory ChatMessageMenuResult.reaction(
    Reaction reaction, {
    required Rect slot,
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
  const ChatMessageMenuReactionResult(this.reaction, {required this.slot});

  /// The chosen reaction.
  final Reaction reaction;

  /// Where the chosen slot was, in global coordinates, as it was pressed:
  /// what the reaction can fly from once the menu has gone.
  final Rect slot;

  @override
  bool operator ==(Object other) =>
      other is ChatMessageMenuReactionResult &&
      other.reaction == reaction &&
      other.slot == slot;

  @override
  int get hashCode => Object.hash(reaction, slot);
}
