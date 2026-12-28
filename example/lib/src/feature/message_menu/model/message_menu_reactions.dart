import 'package:chat_scroll_view_example/src/feature/message/model/message_reactions_binding.dart';
import 'package:chat_ui/chat_ui.dart' show MessageReactors;
import 'package:content_assets/content_assets.dart' show ContentAssetScope;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable, immutable;

/// What the message menus of one chat take of its reactions: what the strip
/// offers over a message, what the full picker lists beside it, and who
/// reacted.
@immutable
final class MessageMenuReactions {
  /// The reactions of the chat of [binding].
  const MessageMenuReactions({
    required this.binding,
    required this.recents,
    this.picker,
  });

  /// The chat's reaction seams.
  final MessageReactionsBinding binding;

  /// The user's reactions lately, the newest first.
  final List<Reaction> Function() recents;

  /// What the full picker is made of; null opens none.
  final MessageMenuPickerContent? picker;

  /// What the strip offers over the message at row [id] now.
  ReactionStrip stripAt(int id) => switch (binding) {
    MessageReactionsBinding(:final chat?, :final set) => chat.stripAt(
      id,
      setOrder: set.order,
      recents: recents(),
    ),
    _ => none,
  };

  /// The user's own reactions of the message at row [id].
  Set<Reaction> chosenAt(int id) =>
      binding.chat?.effectiveAt(id).own.toSet() ?? const {};

  /// Who reacted to the message at row [id]; null where the menu has no row
  /// of it.
  MessageReactors? reactorsAt(int id) => switch (binding) {
    MessageReactionsBinding(:final chat?, :final kind) => switch (chat
        .reactorsAt(id, kind: kind)) {
      final reactors? when reactors.hasMenuRow => reactors,
      _ => null,
    },
    _ => null,
  };

  /// No strip.
  static const ReactionStrip none = (
    reactions: [],
    expands: false,
    flatGrid: false,
  );
}

/// What the message menu's full reaction picker lists beside the strip's
/// reactions, and where it stands.
@immutable
final class MessageMenuPickerContent {
  /// The picker's content.
  const MessageMenuPickerContent({
    required this.assets,
    required this.packs,
    required this.search,
    this.keyboard,
  });

  /// The app's content.
  final ContentAssetScope assets;

  /// The installed packs of custom emoji.
  final CollectionSource packs;

  /// The picker's own search of emoji.
  final SearchSource search;

  /// How far the soft keyboard reaches up, frame by frame; null for a picker
  /// that takes the view's insets.
  final ValueListenable<double>? keyboard;
}
