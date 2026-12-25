import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_entries.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        MessageMenuContent,
        MessageMenuEntry,
        MessageMenuPolicy,
        MessageReactors;
import 'package:content_model/content_model.dart'
    show MediaItem, PackId, Reaction, ReactionStrip;
import 'package:flutter/foundation.dart';
import 'package:message_media/message_media.dart' show MediaItemAction;

/// What one **message menu request** opens: the policy's entries, and what
/// each of them acts on, read once as the menu opens. The chrome draws it,
/// and the chosen row runs on it, so a row acts on what the user saw.
@immutable
final class MessageMenuOffer {
  /// An offer over [request].
  const MessageMenuOffer({
    required this.request,
    required this.policy,
    required this.entries,
    required this.strip,
    this.chosen = const {},
    this.reactors,
    this.targets = const [],
    this.content,
    this.emojiPacks = const [],
    this.mediaTargets = const [],
    this.itemActions = const {},
    this.saveEntry,
    this.excluded = const {},
  });

  /// The press.
  final ChatMessageMenuRequest request;

  /// The platform whose entries and labels these are.
  final MessageMenuPolicy policy;

  /// The entries, in order.
  final List<MessageMenuEntry> entries;

  /// What the reaction strip offers; no reactions for no strip.
  final ReactionStrip strip;

  /// The user's own reactions of the message, marked in the strip and the
  /// picker.
  final Set<Reaction> chosen;

  /// Who reacted, a row and its page in the menu; null for no row.
  final MessageReactors? reactors;

  /// The messages Copy, Forward and Delete act on: the selected ones over a
  /// selection, else the pressed one.
  final List<int> targets;

  /// The sticker or GIF the message is, or null.
  final MessageMenuContent? content;

  /// The packs [MessageMenuEntry.emojiPacks] opens.
  final List<PackId> emojiPacks;

  /// The media [MessageMenuEntry.media]'s rows act on: the pressed item, or
  /// beside the media what the platform reaches.
  final List<MediaItem> mediaTargets;

  /// The actions offered on [mediaTargets]' item when it is one alone.
  final Set<MediaItemAction> itemActions;

  /// How [mediaTargets] are saved; null for no save.
  final ChatSaveEntry? saveEntry;

  /// The ids of the rows the host leaves out.
  final Set<String> excluded;
}
