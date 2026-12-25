import 'dart:async';
import 'dart:developer' as dev;

import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_link_preview.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';

/// What a draft keeps of an edit under way beside its text.
typedef ChatDraftEdit = ({int id, MediaItemId? item, ComposerDraft? beneath});

/// Keeps one chat's [DraftStore] record equal to its composer: written a
/// moment after the text, the edit target or the link preview's draft fields
/// change, removed when the composer is empty and not editing.
///
/// The write is debounced because a record is the whole markdown and a
/// keystroke changes it: typing costs one write when the user pauses, not one
/// per key. [flush] writes at once for the moments the user may not come back
/// to (leaving the chat, the app hiding), [discard] drops the record when a
/// send has made the draft a message.
///
/// A write that fails is logged and retried on the next change or flush; the
/// composer never waits on storage.
final class ChatDraftSync {
  /// Starts keeping [chatId]'s record equal to [composer], [editing] and
  /// [linkPreview].
  ///
  /// [saved] is what the store holds now, so a draft just restored is not
  /// written back unchanged.
  ChatDraftSync({
    required this.store,
    required this.chatId,
    required this.composer,
    required this.editing,
    required this.editOf,
    required ComposerDraft? saved,
    this.linkPreview,
    this.debounce = defaultDebounce,
  }) : _saved = saved {
    composer.text.addListener(_onChange);
    editing.addListener(_onChange);
    _linkPreviewChanges?.addListener(_onChange);
    // Text typed before the record was read differs from it already.
    if (_current() != _saved) _onChange();
  }

  /// How long the composer must be still before its draft is written.
  static const Duration defaultDebounce = Duration(milliseconds: 500);

  /// The store written to.
  final DraftStore store;

  /// The chat the record belongs to.
  final ChatId chatId;

  /// The composer whose text is the draft.
  final ComposerController composer;

  /// Notifies when the message being edited changes.
  final Listenable editing;

  /// The message being edited, its album item and the draft beneath the edit;
  /// null when none is. Part of the draft.
  final ChatDraftEdit? Function() editOf;

  /// The link preview whose options and dismissal are part of the draft;
  /// null keeps none.
  final ChatLinkPreview? linkPreview;

  late final Listenable? _linkPreviewChanges = switch (linkPreview) {
    final preview? => ListenableBridge(preview.draftChanged),
    null => null,
  };

  /// The pause before a change is written.
  final Duration debounce;

  Timer? _timer;
  ComposerDraft? _saved;
  var _failed = false;
  var _disposed = false;

  void _onChange() {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(debounce, flush);
  }

  /// Writes the composer's draft now, unless the store already holds it.
  void flush() {
    if (_disposed) return;
    _timer?.cancel();
    _timer = null;
    _save(_current());
  }

  /// Removes the record at once and cancels a pending write: the draft was
  /// sent.
  void discard() {
    if (_disposed) return;
    _timer?.cancel();
    _timer = null;
    _save(null);
  }

  /// Writes what is pending and stops listening.
  void dispose() {
    if (_disposed) return;
    flush();
    _disposed = true;
    composer.text.removeListener(_onChange);
    editing.removeListener(_onChange);
    _linkPreviewChanges?.removeListener(_onChange);
  }

  // Drafts are composer state, not a wire body: no detection, no trim, and a
  // unicode emoji keeps its reference, so what comes back is what was there.
  ComposerDraft? _current() {
    final text = composer.richText;
    final edit = editOf();
    if (text.isEmpty && edit == null) return null;
    return ComposerDraft(
      markdown: ChatBodyMarkdown.encodeDraft(text),
      editing: edit?.id,
      editingItem: edit?.item,
      beneath: edit?.beneath,
      linkPreview: linkPreview?.draft ?? ChatLinkPreviewDraft.empty,
    );
  }

  void _save(ComposerDraft? draft) {
    if (draft == _saved && !_failed) return;
    _saved = draft;
    _failed = false;
    unawaited(
      store.write(chatId, draft).catchError((Object error, StackTrace stack) {
        _failed = true;
        dev.log(
          'Saving the draft failed',
          name: 'chat_draft',
          error: error,
          stackTrace: stack,
        );
      }),
    );
  }
}
