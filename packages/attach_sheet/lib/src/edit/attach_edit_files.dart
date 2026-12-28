import 'dart:async';
import 'dart:io' show File;
import 'dart:math' as math;

import 'package:attach_model/attach_model.dart' as model;
import 'package:attach_sheet/src/debug/attach_edit_op.dart';
import 'package:content_model/content_model.dart'
    show ChatDiagnostics, ChatEventCategory, ChatEventLevel;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show RecipeAssetId;
import 'package:mpx_editor/mpx_editor.dart' as editor;

/// The files of the edits, shared by everything that names them: the open
/// editor, the attach drafts and what was sent. One per app, over one
/// directory that outlives the process and holds nothing else.
///
/// ## Who deletes
///
/// A file goes when the last that names it lets go. Each side asks the
/// others at that moment, so nothing counts references and a crash leaves
/// at worst a file for the [sweep]:
///
/// | Lets go | Asks |
/// | --- | --- |
/// | an editor (a replaced or dropped result, the end of its open) | the chat's draft, the other editors, [sent] |
/// | the draft store (a write without the file, a discard) | the editors, [sent] |
/// | the host ([letGo], after a draft was handed over) | the editors, [sent] |
///
/// What [sent] names is never deleted here; when a message goes with its
/// file, the next [sweep] takes it.
final class AttachEditFiles {
  /// The files in [directory]. [sent] answers every file a publish job or a
  /// message still reads; it is asked before anything is deleted, and a
  /// failure of it deletes nothing.
  AttachEditFiles(this.directory, {this.sent = _nothing});

  static Future<Set<model.EditFile>> _nothing() async => const {};

  /// Where the files are.
  final editor.EditFiles directory;

  /// Every file that was sent and is still read.
  final Future<Set<model.EditFile>> Function() sent;

  final Set<AttachEditHold> _holds = {};
  final math.Random _random = math.Random.secure();
  int _minted = 0;

  /// The files as the attach draft store writes and deletes them.
  late final model.DraftFiles drafts = _DraftFiles(this);

  /// Opens the files to an editor, holding [files] (those of the results it
  /// starts with). [drafted] answers the files the draft of its chat names.
  AttachEditHold hold({
    Iterable<model.EditFile> files = const [],
    Future<Set<model.EditFile>> Function() drafted = _nothing,
  }) {
    final hold = AttachEditHold._(this, drafted, {...files});
    _holds.add(hold);
    return hold;
  }

  /// Deletes those of [files] that nothing names: a sent draft's, once what
  /// was sent names its own.
  Future<void> letGo(Set<model.EditFile> files) => _letGo(files);

  /// Deletes every file nothing names, [drafted] answering those the drafts
  /// of all chats do. The host calls it once at start.
  Future<void> sweep(Future<Set<model.EditFile>> Function() drafted) async {
    // Listed first: a file made while the rest is asked for is not in it.
    final there = {
      for (final name in await directory.list()) model.EditFile(name.value),
    };
    if (there.isEmpty) return;
    final gone = await _letGo(there, drafted: drafted);
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.attach,
      AttachEditOp.filesSwept,
      fields: () => {'files': gone},
    );
  }

  bool _isHeld(model.EditFile file) =>
      _holds.any((hold) => hold._files.contains(file));

  // Answers how many went.
  Future<int> _letGo(
    Set<model.EditFile> files, {
    Future<Set<model.EditFile>> Function()? drafted,
  }) async {
    if (files.isEmpty) return 0;
    try {
      final named = {...?await drafted?.call(), ...await sent()};
      // The editors last, and at once with the delete: one may have opened
      // meanwhile.
      final gone = {
        for (final file in files)
          if (!named.contains(file) && !_isHeld(file)) RecipeAssetId(file.name),
      };
      if (gone.isNotEmpty) await directory.delete(gone);
      return gone.length;
    } on Object catch (error, stackTrace) {
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.attach,
        AttachEditOp.fileNotDeleted,
        error: error,
        stackTrace: stackTrace,
      );
      return 0;
    }
  }

  model.EditFile _mint() => model.EditFile(
    'recipe-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
    '-${_minted++}-${_random.nextInt(1 << 32).toRadixString(36)}',
  );
}

/// The files as one editor uses them. It holds every file it was opened with
/// or wrote until it deletes it or is [dispose]d.
final class AttachEditHold implements editor.EditFiles {
  AttachEditHold._(this._owner, this._drafted, this._files);

  final AttachEditFiles _owner;
  final Future<Set<model.EditFile>> Function() _drafted;
  final Set<model.EditFile> _files;
  bool _isDisposed = false;

  editor.EditFiles get _directory => _owner.directory;

  void _take(RecipeAssetId name) {
    if (!_isDisposed) _files.add(model.EditFile(name.value));
  }

  // An encoder writes at the path it is given, without [write].
  @override
  String? pathOf(RecipeAssetId name) {
    _take(name);
    return _directory.pathOf(name);
  }

  @override
  editor.EditSource sourceOf(RecipeAssetId name) => _directory.sourceOf(name);

  @override
  Future<void> prepare() => _directory.prepare();

  @override
  Future<Set<RecipeAssetId>> list() => _directory.list();

  @override
  Future<void> write(RecipeAssetId name, Uint8List bytes) {
    _take(name);
    return _directory.write(name, bytes);
  }

  /// Lets [names] go: each is deleted unless something else names it.
  @override
  Future<void> delete(Set<RecipeAssetId> names) {
    final files = {for (final name in names) model.EditFile(name.value)};
    _files.removeAll(files);
    return _owner._letGo(files, drafted: _drafted);
  }

  /// Lets every file go: the editor is gone.
  Future<void> dispose() {
    if (_isDisposed) return Future.value();
    _isDisposed = true;
    _owner._holds.remove(this);
    return _owner._letGo(_files, drafted: _drafted);
  }
}

final class _DraftFiles implements model.DraftFiles {
  _DraftFiles(this._owner);

  final AttachEditFiles _owner;

  @override
  Future<model.EditFile> write(Uint8List bytes) async {
    final file = _owner._mint();
    final name = RecipeAssetId(file.name);
    try {
      await _owner.directory.write(name, bytes);
    } on Object {
      await _owner.directory.delete({name});
      rethrow;
    }
    return file;
  }

  @override
  Future<Uint8List?> read(model.EditFile file) async {
    final name = RecipeAssetId(file.name);
    if (!(await _owner.directory.list()).contains(name)) return null;
    return switch (_owner.directory.sourceOf(name)) {
      editor.EditSource$File(:final path) => await _read(path),
      editor.EditSource$Bytes(:final bytes) => bytes,
      editor.EditSource$Image() => null,
    };
  }

  static Future<Uint8List> _read(String path) => File(path).readAsBytes();

  @override
  Future<void> delete(model.EditFile file) => _owner._letGo({file});
}
