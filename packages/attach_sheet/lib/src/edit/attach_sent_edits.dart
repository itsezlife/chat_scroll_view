import 'dart:async';
import 'dart:io' show File;
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart' as model;
import 'package:attach_sheet/src/debug/attach_edit_op.dart';
import 'package:attach_sheet/src/edit/attach_edit_files.dart';
import 'package:attach_sheet/src/edit/attach_edit_results.dart';
import 'package:attach_sheet/src/edit/attach_originals.dart';
import 'package:attach_sheet/src/prepare/attach_preparation.dart'
    show CapturedFileOf;
import 'package:content_model/content_model.dart'
    show ChatDiagnostics, ChatEventCategory, ChatEventLevel, KeyValueStore;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart' as editor;
import 'package:mpx_library/mpx_library.dart';

/// Whether an edited photo's file is there to be sent.
enum AttachEditRemake {
  /// It is there, or was made again.
  made,

  /// It is gone and cannot be made: its edit, a file of it or the original is
  /// gone too.
  lost,

  /// It is gone and could not be made this time (an original still to be
  /// downloaded, a sticker not loaded, no space): another try may.
  unavailable,
}

/// The edits of what was sent, kept until they are uploaded, so an edited
/// photo whose rendered file went missing is made again from its recipe and
/// its original.
///
/// An item is known by any file of its edit: that is what a message's payload
/// names. The host [keep]s each edited item as it sends it and [drop]s it once
/// no publish job reads it. While it is kept, [filesOf] is what
/// [AttachEditFiles.sent] has to name for it.
///
/// ```text
/// send ──► keep(item) ──► upload ──► drop(files)
///                           │ file gone
///                           └─► make(file): made │ lost │ unavailable
/// ```
///
/// A photo that is lost is never sent as it was picked: only [replace], with a
/// picture the user chose after being told, stands in for it.
final class AttachSentEdits {
  /// The edits kept in [storage], their files among [files]. Originals come
  /// from [library], asked for when one is needed, and [capturedFile]; [encoder] and [entityPicture] are the
  /// editor's.
  AttachSentEdits({
    required KeyValueStore storage,
    required AttachEditFiles files,
    required PixelEncoder encoder,
    MediaLibrary? Function()? library,
    CapturedFileOf? capturedFile,
    editor.EntityPicture? entityPicture,
  }) : _files = files,
       _encoder = encoder,
       _entityPicture = entityPicture,
       _library = library,
       _capturedFile = capturedFile,
       _released = _Released(files.drafts) {
    _records = model.AttachDraftStore(storage, files: _released);
  }

  final AttachEditFiles _files;
  final PixelEncoder _encoder;
  final editor.EntityPicture? _entityPicture;
  final MediaLibrary? Function()? _library;
  final CapturedFileOf? _capturedFile;
  final _Released _released;
  late final model.AttachDraftStore _records;

  // One rendering of a file at a time: a job and a retry may ask together.
  final Map<RecipeAssetId, Future<AttachEditRemake>> _$making = {};
  int _made = 0;

  // A record of a chat's own is under the chat's key; a sent item's, under a
  // file no other item has.
  static String _keyOf(model.EditFile file) => 'sent.${file.name}';

  /// Keeps the edits of [item], which is being sent; nothing for one without
  /// files of its own. Call it before the files are let go of by the draft.
  ///
  /// Never fails: an item that could not be kept is sent all the same.
  Future<void> keep(model.AttachItem item) async {
    final file = switch (AttachEditResults.fileOf(item.derived?.localKey)) {
      final rendered? => model.EditFile(rendered.value),
      null => item.edits?.files.firstOrNull,
    };
    if (item.edits == null || file == null) return;
    try {
      await _records.write(_keyOf(file), model.AttachDraft(items: [item]));
      await _letGo();
    } on Object catch (error, stackTrace) {
      _tell(AttachEditOp.sentEditNotKept, error, stackTrace);
    }
  }

  /// Forgets the items with [files]: they are uploaded, or not sent after all.
  /// Files nothing else names are deleted.
  Future<void> drop(Iterable<model.EditFile> files) async {
    try {
      for (final file in files) {
        await _records.discard(_keyOf(file));
      }
      await _letGo();
    } on Object catch (error, stackTrace) {
      _tell(AttachEditOp.fileNotDeleted, error, stackTrace);
    }
  }

  /// Every file the kept items with [files] are made of. Fails when the store
  /// cannot be read.
  Future<Set<model.EditFile>> filesOf(Iterable<model.EditFile> files) async => {
    for (final file in files) ...await _records.filesOf(_keyOf(file)),
  };

  /// The paths of the originals that the kept item with [files] is made of;
  /// null when none is kept. Fails with a [FormatException] when its record
  /// cannot be read.
  Future<Set<String>?> originalsOf(Iterable<model.EditFile> files) async {
    for (final file in files) {
      final paths = await _records.pathsOf(_keyOf(file));
      if (paths != null) return paths;
    }
    return null;
  }

  /// Sees that the rendered [file] of an edited photo is there, making it
  /// again when it is not. Never fails.
  Future<AttachEditRemake> make(RecipeAssetId file) =>
      _once(file, () => _make(file));

  /// As [make], for [item] of a draft, which is not kept here: true to its own
  /// edits. An item whose edits are applied when it is prepared has no such
  /// file, and what it misses is lost.
  Future<AttachEditRemake> makeOf(model.AttachItem item) async =>
      switch (AttachEditResults.fileOf(item.derived?.localKey)) {
        final file? => await _once(file, () => _make(file, item: item)),
        null => AttachEditRemake.lost,
      };

  /// Renders the encoded [picture] as an unedited photo into [file]: what the
  /// user chose in place of an edit that is lost. False when it is no picture
  /// or cannot be written.
  Future<bool> replace(RecipeAssetId file, Uint8List picture) async =>
      await _once(file, () async {
        try {
          final source = editor.EditSource.bytes(picture);
          late MediaDimensions size;
          final probe = await source.load((full) {
            size = full;
            return const MediaDimensions(1, 1);
          });
          probe.image.dispose();
          await _render(
            file,
            source,
            EditRecipe(source: RecipeSource(size)),
            const ExportSettings(),
          );
          return AttachEditRemake.made;
        } on Object catch (error, stackTrace) {
          return _failed(error, stackTrace);
        }
      }) ==
      AttachEditRemake.made;

  /// The path of [file]; null where edits have none.
  String? pathOf(RecipeAssetId file) => _files.directory.pathOf(file);

  Future<AttachEditRemake> _once(
    RecipeAssetId file,
    Future<AttachEditRemake> Function() work,
  ) {
    if (_$making[file] case final making?) return making;
    return _$making[file] = work().whenComplete(() {
      // Answering the removed future here would wait for itself.
      unawaited(_$making.remove(file));
    });
  }

  // Of [item], or of the one kept with [file].
  Future<AttachEditRemake> _make(
    RecipeAssetId file, {
    model.AttachItem? item,
  }) async {
    final path = pathOf(file);
    if (path == null) return AttachEditRemake.lost;
    if (File(path).existsSync()) return AttachEditRemake.made;
    void Function()? release;
    try {
      final edited =
          item ??
          (await _records.read(
            _keyOf(model.EditFile(file.value)),
          ))?.items.firstOrNull;
      final result = edited == null ? null : AttachEditResults.resultOf(edited);
      if (edited == null || result == null) {
        return _failed(const AttachOriginalMissing(), StackTrace.current);
      }
      final original = await AttachOriginals(
        library: _library?.call(),
        capturedFile: _capturedFile,
      ).leaseOf(edited);
      release = original.release;
      await _render(
        file,
        editor.EditSource.file(original.path),
        result.recipe,
        result.settings,
      );
      _emit(AttachEditRemake.made);
      return AttachEditRemake.made;
    } on Object catch (error, stackTrace) {
      return _failed(error, stackTrace);
    } finally {
      release?.call();
    }
  }

  // Written beside the file and then moved to its name: a half-written one
  // would be sent.
  Future<void> _render(
    RecipeAssetId file,
    editor.EditSource source,
    EditRecipe recipe,
    ExportSettings settings,
  ) async {
    final directory = _files.directory;
    await directory.prepare();
    final draft = RecipeAssetId(
      'remade-${DateTime.now().microsecondsSinceEpoch}-${_made++}'
      '-${file.value}',
    );
    final path = directory.pathOf(draft)!;
    try {
      const scenario = editor.EditScenario.attach;
      final still = await editor.EditRender.still(
        source: source,
        recipe: recipe,
        encoder: _encoder,
        output: settings.photoHd
            ? scenario.hdOutput ?? scenario.output
            : scenario.output,
        outputPath: path,
        maxBytes: scenario.limits.maxBytes,
        content: editor.RenderContent(
          asset: directory.sourceOf,
          entityPicture: _entityPicture,
        ),
      );
      if (still.bytes case final bytes?) {
        await File(path).writeAsBytes(bytes, flush: true);
      }
      await File(path).rename(directory.pathOf(file)!);
    } on Object {
      await directory.delete({draft});
      rethrow;
    }
  }

  AttachEditRemake _failed(Object error, StackTrace stackTrace) {
    final result = switch (error) {
      AttachOriginalMissing() ||
      LibraryAssetUnavailable() ||
      UnsupportedError() ||
      FormatException() ||
      editor.EditRenderFailed(
        code: editor.EditRenderFailed.unreadableSource ||
            editor.EditRenderFailed.missingAsset,
      ) => AttachEditRemake.lost,
      _ => AttachEditRemake.unavailable,
    };
    _emit(result, error: error, stackTrace: stackTrace);
    return result;
  }

  // The files the records no longer name are let go of here, not while the
  // record store works: who else names them is asked, and one of those asked
  // is this store.
  Future<void> _letGo() async {
    final files = _released.take();
    if (files.isNotEmpty) await _files.letGo(files);
  }

  static void _emit(
    AttachEditRemake result, {
    Object? error,
    StackTrace? stackTrace,
  }) => ChatDiagnostics.current.emit(
    result == AttachEditRemake.made
        ? ChatEventLevel.info
        : ChatEventLevel.warning,
    ChatEventCategory.attach,
    AttachEditOp.editRemade,
    error: error,
    stackTrace: stackTrace,
    fields: () => {'result': result.name},
  );

  static void _tell(AttachEditOp op, Object error, StackTrace stackTrace) =>
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.attach,
        op,
        error: error,
        stackTrace: stackTrace,
      );
}

// The files of the drafts, whose deletes wait to be taken.
final class _Released implements model.DraftFiles {
  _Released(this._inner);

  final model.DraftFiles _inner;
  Set<model.EditFile> _files = {};

  Set<model.EditFile> take() {
    final files = _files;
    _files = {};
    return files;
  }

  @override
  Future<model.EditFile> write(Uint8List bytes) => _inner.write(bytes);

  @override
  Future<Uint8List?> read(model.EditFile file) => _inner.read(file);

  @override
  Future<void> delete(model.EditFile file) async => _files.add(file);
}
