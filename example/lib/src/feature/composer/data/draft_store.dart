import 'package:chat_composer/chat_composer.dart'
    show LinkPreviewDismissalState;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// The unsent text of each chat's composer, as a composer keeps it.
abstract interface class DraftStore {
  /// The draft saved for [chatId], or null when none is saved.
  Future<ComposerDraft?> read(ChatId chatId);

  /// Saves [draft] for [chatId], or removes the saved one when [draft] is
  /// null.
  ///
  /// [read] sees the write as soon as this is called; the returned future
  /// completes when it is kept.
  Future<void> write(ChatId chatId, ComposerDraft? draft);
}

/// The unsent state of one chat's composer: the markdown the wire would
/// carry, the message being edited when the composer was in edit mode (with
/// the draft it stands over), and the link preview fields.
@immutable
final class ComposerDraft {
  /// A draft of [markdown], for editing message [editing] when it is not
  /// null, with the link preview fields of [linkPreview].
  const ComposerDraft({
    required this.markdown,
    this.editing,
    this.editingItem,
    this.beneath,
    this.linkPreview = ChatLinkPreviewDraft.empty,
  }) : assert(
         editing != null || (editingItem == null && beneath == null),
         'Only an edit has an item and a draft beneath it.',
       );

  /// The composer's text as markdown, with the blanks the user left in it.
  final String markdown;

  /// The id of the message the draft edits, or null for a new message.
  final int? editing;

  /// The album item the edit was opened on, or null for none.
  final MediaItemId? editingItem;

  /// The new message's draft the edit stands over: it comes back once the
  /// edit ends.
  final ComposerDraft? beneath;

  /// The link preview's options, the message's `invertMedia` and the
  /// dismissal state.
  final ChatLinkPreviewDraft linkPreview;

  @override
  bool operator ==(Object other) =>
      other is ComposerDraft &&
      other.markdown == markdown &&
      other.editing == editing &&
      other.editingItem == editingItem &&
      other.beneath == beneath &&
      other.linkPreview == linkPreview;

  @override
  int get hashCode =>
      Object.hash(markdown, editing, editingItem, beneath, linkPreview);

  @override
  String toString() =>
      'ComposerDraft(editing: $editing, ${markdown.length} chars)';
}

/// The link preview fields of a draft: the options, the message's
/// [invertMedia] and the dismissal state, which is never sent.
@immutable
final class ChatLinkPreviewDraft {
  /// The fields of a draft.
  const ChatLinkPreviewDraft({
    this.options,
    this.invertMedia = false,
    this.dismissal,
  });

  /// Nothing to keep.
  static const ChatLinkPreviewDraft empty = ChatLinkPreviewDraft();

  /// The options of the preview the draft showed, if any.
  final LinkPreviewOptions? options;

  /// Whether the message puts its media above its text.
  final bool invertMedia;

  /// What the dismissal had turned off; null when nothing.
  final LinkPreviewDismissalState? dismissal;

  /// Whether there is nothing to keep.
  bool get isEmpty => options == null && !invertMedia && dismissal == null;

  @override
  bool operator ==(Object other) =>
      other is ChatLinkPreviewDraft &&
      other.options == options &&
      other.invertMedia == invertMedia &&
      other.dismissal == dismissal;

  @override
  int get hashCode => Object.hash(options, invertMedia, dismissal);
}
