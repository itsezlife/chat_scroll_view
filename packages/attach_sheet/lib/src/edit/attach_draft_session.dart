import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/debug/attach_edit_op.dart';
import 'package:attach_sheet/src/edit/attach_edit_files.dart';
import 'package:attach_sheet/src/edit/attach_edit_results.dart';
import 'package:content_model/content_model.dart'
    show ChatCorrelation, ChatDiagnostics, ChatEventCategory, ChatEventLevel;
import 'package:flutter/foundation.dart';

/// One chat's attach draft over one open of the picker: read before it
/// opens, written while the user picks, and ended with it.
///
/// ```dart
/// final draft = AttachDraftSession(store: store, files: files, chatKey: key);
/// if (await draft.read(lost: gone) case final kept?) {
///   selection.restoreDraft(kept);
/// }
/// draft.follow(selection);
/// // the sheet
/// await (wasSent ? draft.handOver() : draft.discard());
/// ```
///
/// The process may end at any moment in between: what the user picked and
/// edited until then is there on the next open. A change of the items is
/// written at once, typing in a caption when it pauses.
///
/// Keeping a draft is never what a user waits for or hears about: a failure
/// is a diagnostics event.
final class AttachDraftSession {
  /// The draft of [chatKey] in [store], its files in [files].
  AttachDraftSession({
    required AttachDraftStore store,
    required AttachEditFiles files,
    required this.chatKey,
    this.captionPause = const Duration(seconds: 1),
  }) : _store = store,
       _files = files;

  final AttachDraftStore _store;
  final AttachEditFiles _files;

  /// The chat, as the store names it.
  final String chatKey;

  /// How long typing in a caption rests before it is written.
  final Duration captionPause;

  AttachSelection? _selection;
  Timer? _captionTimer;
  bool _isScheduled = false;
  AttachDraft? _written;

  /// The files the kept draft names.
  Future<Set<EditFile>> named() => _store.filesOf(chatKey);

  /// The draft kept, or null when there is none.
  ///
  /// [lost] answers the items whose source is gone (an asset deleted, a
  /// capture evicted, a browser's file after a reload): they are left out. An
  /// edit whose files are gone or that cannot be read is left out of its
  /// item, which comes back as it was picked.
  Future<AttachDraft?> read({
    Future<Set<AttachItemId>> Function(List<AttachItem> items)? lost,
  }) async {
    try {
      final kept = await _store.read(chatKey);
      if (kept == null) return null;
      final gone = await lost?.call(kept.items) ?? const {};
      final there = {
        for (final name in await _files.directory.list()) EditFile(name.value),
      };
      var unedited = 0;
      final items = <AttachItem>[];
      for (final item in kept.items) {
        if (gone.contains(item.id)) continue;
        final isWhole =
            !item.isEdited ||
            (AttachEditResults.resultOf(item) != null &&
                there.containsAll(item.edits!.files));
        if (!isWhole) unedited++;
        items.add(isWhole ? item : item.withoutEdits());
      }
      if (gone.isNotEmpty || unedited > 0) {
        _emit(
          ChatEventLevel.debug,
          AttachEditOp.draftRestored,
          fields: () => {'lost': gone.length, 'unedited': unedited},
        );
      }
      return items.isEmpty
          ? null
          : AttachDraft(items: items, caption: kept.caption);
    } on Object catch (error, stackTrace) {
      _failed(error, stackTrace);
      return null;
    }
  }

  /// Writes [selection] from now on, whenever it changes.
  void follow(AttachSelection selection) {
    _unfollow();
    _selection = selection;
    selection.changes.addListener(_itemsChanged);
    selection.captionChanges.addListener(_captionChanged);
  }

  /// The draft was sent and what was sent is journaled: it is dropped, and
  /// those of its files the send does not read are deleted.
  Future<void> handOver() async {
    _unfollow();
    try {
      await _files.letGo(await _store.handOver(chatKey));
    } on Object catch (error, stackTrace) {
      _failed(error, stackTrace);
    }
  }

  /// The user let the draft go.
  Future<void> discard() async {
    _unfollow();
    try {
      await _store.discard(chatKey);
    } on Object catch (error, stackTrace) {
      _failed(error, stackTrace);
    }
  }

  void _unfollow() {
    _captionTimer?.cancel();
    _captionTimer = null;
    _selection?.changes.removeListener(_itemsChanged);
    _selection?.captionChanges.removeListener(_captionChanged);
    _selection = null;
  }

  // One write for the changes of one event (an album selected at once).
  void _itemsChanged() {
    if (_isScheduled) return;
    _isScheduled = true;
    scheduleMicrotask(() {
      _isScheduled = false;
      _write();
    });
  }

  void _captionChanged() {
    _captionTimer?.cancel();
    _captionTimer = Timer(captionPause, _write);
  }

  void _write() {
    final selection = _selection;
    if (selection == null) return;
    _captionTimer?.cancel();
    final draft = selection.draft;
    if (draft == _written) return;
    _written = draft;
    unawaited(
      _store.write(chatKey, draft).onError<Object>((error, stackTrace) {
        // The next change tries again.
        _written = null;
        _failed(error, stackTrace);
      }),
    );
  }

  void _failed(Object error, StackTrace stackTrace) => _emit(
    ChatEventLevel.warning,
    AttachEditOp.draftNotKept,
    error: error,
    stackTrace: stackTrace,
  );

  void _emit(
    ChatEventLevel level,
    AttachEditOp op, {
    ValueGetter<Map<String, Object>>? fields,
    Object? error,
    StackTrace? stackTrace,
  }) => ChatDiagnostics.current.emit(
    level,
    ChatEventCategory.attach,
    op,
    correlation: ChatCorrelation(chatId: chatKey),
    fields: fields,
    error: error,
    stackTrace: stackTrace,
  );
}
