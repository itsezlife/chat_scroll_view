import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// What the screen does with what the composer produces: a message's body
/// and, from the composer, its link preview fields.
typedef ChatBodySender = Future<void> Function(ChatOutgoingMessage message);

/// Saves the edited [body] of message [id].
typedef ChatBodyEditor = Future<void> Function(int id, String body);

/// Asks the user whether to clear the recent content of [kind]; true when
/// they agreed.
typedef ClearRecentsConfirm = Future<bool> Function(SemanticKind kind);

/// Where a composer's work goes: the chat it is in carries each of these
/// out.
@immutable
final class ComposerActions {
  /// Sends through [send], saves an edit through [edit] and asks before the
  /// recents are cleared through [confirmClearRecents].
  const ComposerActions({
    required this.send,
    required this.edit,
    required this.confirmClearRecents,
    this.sendPastedMedia,
    this.openPack,
    this.editPack,
    this.libraryEdited,
  });

  /// Sends a message.
  final ChatBodySender send;

  /// Saves an edit.
  final ChatBodyEditor edit;

  /// Asks before the recents are cleared.
  final ClearRecentsConfirm confirmClearRecents;

  /// Takes media pasted into the text; false when it was not sent, and the
  /// text that came with it goes in.
  final Future<bool> Function(List<PastedMedia> media)? sendPastedMedia;

  /// Opens the sheet of a pack; completes when it has closed.
  final Future<void> Function(PackId id)? openPack;

  /// Takes a pack's edit, with its bulletin; null applies it at once.
  final ValueChanged<LibraryPackEdit>? editPack;

  /// Hears an edit the user asked for (a favourite, a saved GIF, a recent
  /// forgotten) once the library took it.
  final ValueChanged<AppliedEdit>? libraryEdited;
}
