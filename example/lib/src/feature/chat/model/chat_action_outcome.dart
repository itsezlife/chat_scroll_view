import 'package:chat_capabilities/chat_capabilities.dart'
    show CapabilityAction, DenialReason;
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/common/util/chat_copy_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/pack_edits.dart';
import 'package:chat_ui/chat_ui.dart' show ToneSaving;
import 'package:content_model/content_model.dart'
    show AppliedEdit, ContentKey, MediaItemId, PackId, PackKind;
import 'package:flutter/foundation.dart';
import 'package:panel_pages/panel_pages.dart' show PackEditRequest;

/// What a command on the open chat came to, for whoever ran it to carry out
/// on its own surface.
@immutable
sealed class ChatActionOutcome {
  const ChatActionOutcome._();

  /// Nothing to say: the chat shows it, or there was nothing to do.
  const factory ChatActionOutcome.quiet() = ChatActionOutcome$Quiet;

  /// Done, and [notice] says so.
  const factory ChatActionOutcome.done(ChatActionNotice notice) =
      ChatActionOutcome$Done;

  /// Refused: the user may not do [action], for [reason]; nothing changed.
  ///
  /// It is told already: the command reports the attempt to the chat's
  /// capability feedback, which shows it on the topmost surface. Showing it
  /// again would say it twice.
  const factory ChatActionOutcome.denied(
    CapabilityAction action,
    DenialReason reason,
  ) = ChatActionOutcome$Denied;

  /// [feature] has a place here but is not built yet; nothing changed.
  const factory ChatActionOutcome.notBuilt(NotBuilt feature) =
      ChatActionOutcome$NotBuilt;

  /// The message [messageId] goes into the composer to be edited, its text
  /// [content]; [caption] when that is a media message's caption, [item] the
  /// one of its media the edit is of.
  const factory ChatActionOutcome.edits(
    int messageId,
    String content, {
    required bool caption,
    MediaItemId? item,
  }) = ChatActionOutcome$Edits;

  /// The page at [url] opens.
  const factory ChatActionOutcome.opensLink(String url) =
      ChatActionOutcome$OpensLink;

  /// The sheet of [pack], which holds [kind], opens. [canPick] is whether its
  /// items may be sent here; [previewEmoji] shows above it.
  const factory ChatActionOutcome.opensPack(
    PackId pack, {
    required PackKind kind,
    required bool canPick,
    ContentKey? previewEmoji,
  }) = ChatActionOutcome$OpensPack;

  /// One emoji sheet of all [packs] opens.
  const factory ChatActionOutcome.opensEmojiPacks(List<PackId> packs) =
      ChatActionOutcome$OpensEmojiPacks;

  /// Not done yet: the user is asked before [requests] take packs away
  /// (`ChatActions.applyPackEdits` takes the yes).
  const factory ChatActionOutcome.asksPackRemoval(
    List<PackEditRequest> requests,
  ) = ChatActionOutcome$AsksPackRemoval;
}

/// See [ChatActionOutcome.quiet].
final class ChatActionOutcome$Quiet extends ChatActionOutcome {
  /// See [ChatActionOutcome.quiet].
  const ChatActionOutcome$Quiet() : super._();
}

/// See [ChatActionOutcome.done].
final class ChatActionOutcome$Done extends ChatActionOutcome {
  /// See [ChatActionOutcome.done].
  const ChatActionOutcome$Done(this.notice) : super._();

  /// What was done.
  final ChatActionNotice notice;
}

/// See [ChatActionOutcome.denied].
final class ChatActionOutcome$Denied extends ChatActionOutcome {
  /// See [ChatActionOutcome.denied].
  const ChatActionOutcome$Denied(this.action, this.reason) : super._();

  /// What the user may not do.
  final CapabilityAction action;

  /// Why.
  final DenialReason reason;
}

/// See [ChatActionOutcome.notBuilt].
final class ChatActionOutcome$NotBuilt extends ChatActionOutcome {
  /// See [ChatActionOutcome.notBuilt].
  const ChatActionOutcome$NotBuilt(this.feature) : super._();

  /// What is missing.
  final NotBuilt feature;
}

/// See [ChatActionOutcome.edits].
final class ChatActionOutcome$Edits extends ChatActionOutcome {
  /// See [ChatActionOutcome.edits].
  const ChatActionOutcome$Edits(
    this.messageId,
    this.content, {
    required this.caption,
    this.item,
  }) : super._();

  /// The message edited.
  final int messageId;

  /// Its text now, as its markdown.
  final String content;

  /// Whether the text is a media message's caption, which may be cleared.
  final bool caption;

  /// The item the edit was opened on; null for the message.
  final MediaItemId? item;
}

/// See [ChatActionOutcome.opensLink].
final class ChatActionOutcome$OpensLink extends ChatActionOutcome {
  /// See [ChatActionOutcome.opensLink].
  const ChatActionOutcome$OpensLink(this.url) : super._();

  /// The page's address.
  final String url;
}

/// See [ChatActionOutcome.opensPack].
final class ChatActionOutcome$OpensPack extends ChatActionOutcome {
  /// See [ChatActionOutcome.opensPack].
  const ChatActionOutcome$OpensPack(
    this.pack, {
    required this.kind,
    required this.canPick,
    this.previewEmoji,
  }) : super._();

  /// The pack.
  final PackId pack;

  /// What it holds.
  final PackKind kind;

  /// Whether its items may be sent, or inserted, here.
  final bool canPick;

  /// The emoji that was tapped, shown above the sheet; null for none.
  final ContentKey? previewEmoji;
}

/// See [ChatActionOutcome.opensEmojiPacks].
final class ChatActionOutcome$OpensEmojiPacks extends ChatActionOutcome {
  /// See [ChatActionOutcome.opensEmojiPacks].
  const ChatActionOutcome$OpensEmojiPacks(this.packs) : super._();

  /// The packs, each once.
  final List<PackId> packs;
}

/// See [ChatActionOutcome.asksPackRemoval].
final class ChatActionOutcome$AsksPackRemoval extends ChatActionOutcome {
  /// See [ChatActionOutcome.asksPackRemoval].
  const ChatActionOutcome$AsksPackRemoval(this.requests) : super._();

  /// The edits asked about, each with its pack.
  final List<PackEditRequest> requests;
}

/// What a done command tells the user, without its words. Whether it is said
/// at all is the platform's (a desktop copies in silence).
@immutable
sealed class ChatActionNotice {
  const ChatActionNotice._();

  /// [text] is on the clipboard.
  const factory ChatActionNotice.copied(ChatCopyKind kind, String text) =
      ChatActionNotice$Copied;

  /// A file's name is on the clipboard.
  const factory ChatActionNotice.fileNameCopied() =
      ChatActionNotice$FileNameCopied;

  /// The user's lists changed: a favourite, a saved GIF, a recent.
  const factory ChatActionNotice.libraryEdited(AppliedEdit applied) =
      ChatActionNotice$LibraryEdited;

  /// The sound of a message was saved for notifications, or was not: see
  /// [saving].
  const factory ChatActionNotice.toneSaving(ToneSaving saving) =
      ChatActionNotice$ToneSaving;

  /// Packs were added or taken away; [edits] takes a removal back.
  const factory ChatActionNotice.packsEdited(AppliedPackEdits edits) =
      ChatActionNotice$PacksEdited;
}

/// See [ChatActionNotice.copied].
final class ChatActionNotice$Copied extends ChatActionNotice {
  /// See [ChatActionNotice.copied].
  const ChatActionNotice$Copied(this.kind, this.text) : super._();

  /// What was copied.
  final ChatCopyKind kind;

  /// Its plain text.
  final String text;
}

/// See [ChatActionNotice.fileNameCopied].
final class ChatActionNotice$FileNameCopied extends ChatActionNotice {
  /// See [ChatActionNotice.fileNameCopied].
  const ChatActionNotice$FileNameCopied() : super._();
}

/// See [ChatActionNotice.libraryEdited].
final class ChatActionNotice$LibraryEdited extends ChatActionNotice {
  /// See [ChatActionNotice.libraryEdited].
  const ChatActionNotice$LibraryEdited(this.applied) : super._();

  /// The edit as the library took it.
  final AppliedEdit applied;
}

/// See [ChatActionNotice.toneSaving].
final class ChatActionNotice$ToneSaving extends ChatActionNotice {
  /// See [ChatActionNotice.toneSaving].
  const ChatActionNotice$ToneSaving(this.saving) : super._();

  /// What came of it.
  final ToneSaving saving;
}

/// See [ChatActionNotice.packsEdited].
final class ChatActionNotice$PacksEdited extends ChatActionNotice {
  /// See [ChatActionNotice.packsEdited].
  const ChatActionNotice$PacksEdited(this.edits) : super._();

  /// The edits, which wait for their Undo when they took packs away.
  final AppliedPackEdits edits;
}
