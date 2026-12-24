import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuPickerBuilder;
import 'package:chat_ui/chat_ui.dart'
    show ReactionFlight, ReactionPicker, ReactionPickerLayout;
import 'package:content_assets/content_assets.dart' show ContentAssetScope;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

/// What the message menu's full reaction picker takes from the app: its
/// content, its packs of custom emoji and its search, and what a choice in it
/// does.
final class MessageMenuPicker {
  /// The picker of a chat.
  const MessageMenuPicker({
    required this.set,
    required this.assets,
    required this.packs,
    required this.search,
    required this.resultOf,
    required this.onDenied,
    this.keyboard,
  });

  /// What the reactions are drawn with.
  final ReactionSet set;

  /// The app's content.
  final ContentAssetScope assets;

  /// The installed packs of custom emoji.
  final CollectionSource packs;

  /// The picker's own search of emoji.
  final SearchSource search;

  /// What choosing a reaction on the message at row `id` would do now.
  final ReactionTapResult Function(int id, Reaction reaction) resultOf;

  /// Called for a press on a reaction the user may not choose, with why.
  final void Function(ReactionDenial denial) onDenied;

  /// How far the soft keyboard reaches up, frame by frame; null for a picker
  /// that takes the view's insets.
  final ValueListenable<double>? keyboard;

  /// The picker over the message at row [id], whose strip is [strip],
  /// [chosen] of it the user's own, measured by [layout]; null for a strip that does not expand.
  ChatMessageMenuPickerBuilder? builderOf(
    int id,
    ReactionStrip strip, {
    required Set<Reaction> chosen,
    required ReactionFlight? flight,
    required ReactionPickerLayout layout,
  }) => strip.expands
      ? (context, session) => ReactionPicker(
          session: session,
          reactions: strip.reactions,
          set: set,
          assets: assets,
          flat: strip.flatGrid,
          packs: packs,
          search: search,
          chosen: chosen,
          resultOf: (reaction) => resultOf(id, reaction),
          onDenied: onDenied,
          flight: flight,
          keyboard: keyboard,
          layout: layout,
        )
      : null;
}
