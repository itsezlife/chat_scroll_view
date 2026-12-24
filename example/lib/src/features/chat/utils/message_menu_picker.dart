import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuPickerBuilder;
import 'package:chat_ui/chat_ui.dart' show ReactionFlight, ReactionPicker;
import 'package:content_assets/content_assets.dart' show ContentAssetScope;
import 'package:content_model/content_model.dart';

/// What the message menu's full reaction picker takes from the app: its
/// content, its packs of custom emoji and its search, and what the chat's
/// rights say of a custom emoji.
final class MessageMenuPicker {
  /// The picker of a chat.
  const MessageMenuPicker({
    required this.set,
    required this.assets,
    required this.packs,
    required this.search,
    required this.customAvailable,
    required this.onUnavailable,
  });

  /// What the reactions are drawn with.
  final ReactionSet set;

  /// The app's content.
  final ContentAssetScope assets;

  /// The installed packs of custom emoji.
  final CollectionSource packs;

  /// The picker's own search of emoji.
  final SearchSource search;

  /// Whether the user may choose a custom emoji now.
  final bool Function() customAvailable;

  /// Called for a press on one the user may not choose.
  final void Function() onUnavailable;

  /// The picker over a message whose strip is [strip], [chosen] of it the
  /// user's own; null for a strip that does not expand.
  ChatMessageMenuPickerBuilder? builderOf(
    ReactionStrip strip, {
    required Set<Reaction> chosen,
    required ReactionFlight? flight,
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
          customAvailable: customAvailable(),
          onUnavailable: (_) => onUnavailable(),
          flight: flight,
        )
      : null;
}
