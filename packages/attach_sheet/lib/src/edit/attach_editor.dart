import 'dart:async';
import 'dart:io' show File;

import 'package:attach_model/attach_model.dart' hide EditFiles;
import 'package:attach_sheet/src/debug/attach_edit_op.dart';
import 'package:attach_sheet/src/edit/attach_edit_files.dart';
import 'package:attach_sheet/src/edit/attach_edit_results.dart';
import 'package:attach_sheet/src/gallery/attach_picker_selection.dart';
import 'package:attach_sheet/src/prepare/attach_preparation.dart';
import 'package:content_model/content_model.dart'
    show ChatDiagnostics, ChatEventCategory, ChatEventLevel;
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The **attach editor**: the photo editor of one open of the picker, bound
/// to the open's attach selection.
///
/// The host makes one per open and hands it to `AttachSheet.show` or the
/// `ConfirmBoxController`. The Gallery's viewer, the camera's viewer and the
/// confirm box all edit through its [picker], and every place that draws an
/// item draws it edited.
///
/// ## Items
///
/// An accepted edit goes onto the selected item (`AttachItem.edits` and
/// `derived`); an item that was not selected joins the selection with it. A
/// deselected item keeps its edit for as long as the open lasts and joins
/// with it again ([edited]); [drop] ends it for an item that is gone.
///
/// The original is never written: each edit starts from it with the last
/// recipe, so an edit can always be changed or taken back.
///
/// ## Sending and closing
///
/// An accepted edit takes a moment to become a file. Whoever sends or closes
/// waits for [settled] first; the panel's send and the sheet's dismiss do.
/// [dispose] after what was sent is journaled: until then the editor holds
/// the files (see [AttachEditFiles]).
final class AttachEditor {
  /// An editor over [selection], opening what the selection already holds
  /// edited (a restored draft).
  ///
  /// [files] keeps the results, and the host's asset pipeline serves their
  /// pictures (`EditedFetcher`); [drafted] answers the files the chat's draft
  /// names. Originals come from [library], from captures through
  /// [capturedFile], and from files where they are. [encoder] writes the
  /// pictures.
  ///
  /// [skin] carries the host's words, [slots] its content; the rest is the
  /// editor's own (`PickerEditor`).
  AttachEditor({
    required this.selection,
    required AttachEditFiles files,
    required PixelEncoder encoder,
    Future<Set<EditFile>> Function()? drafted,
    this.library,
    this.capturedFile,
    this.onRefused,
    EditSkin skin = const EditorSkin(),
    EditSlots slots = const EditSlots(),
    EditPolicy Function(EditPolicy preset)? policy,
    EntityPicture? entityPicture,
    EditorMemory? memory,
    EntityTextLook textLook = const EntityTextLook(),
  }) {
    final results = <MediaKey, EditResult>{};
    for (final item in selection.items) {
      if (AttachEditResults.resultOf(item) case final result?) {
        final key = keyOf(item);
        results[key] = result;
        _items[key] = item;
        _results[key] = (
          edits: item.edits!,
          derived: item.derived ?? const DerivedOutput(),
        );
      }
    }
    _hold = files.hold(
      files: [for (final kept in _results.values) ...kept.edits.files],
      drafted: drafted ?? () async => const {},
    );
    picker = PickerEditor(
      sourceOf: _originalOf,
      files: _hold,
      encoder: encoder,
      skin: skin,
      slots: slots,
      policy: policy,
      entityPicture: entityPicture,
      memory: memory,
      textLook: textLook,
      results: results,
      onChanged: _changed,
    );
  }

  /// The open's selection.
  final AttachSelection selection;

  /// The device library; null when nothing comes from one.
  final MediaLibrary? library;

  /// Leases a capture's file; null when there are no captures.
  final CapturedFileOf? capturedFile;

  /// Told an edited item the selection would not take, and why.
  void Function(AttachItem item, AttachRefusal reason)? onRefused;

  /// The editor the library picker's surfaces take.
  late final PickerEditor picker;

  late final AttachEditHold _hold;

  // The items the editor was opened on, as they were picked.
  final Map<MediaKey, AttachItem> _items = {};
  final Map<MediaKey, AttachItemResult> _results = {};
  Completer<bool>? _settling;
  bool _isDisposed = false;

  /// Whether an edit is open, or accepted and not yet a file.
  bool get isBusy => switch (picker.state.value) {
    PickerEditState$Idle() => false,
    _ => !_isDisposed,
  };

  /// Completes once nothing is under way, at once when nothing is: true when
  /// every accepted edit is on its item, false when the last one could not be
  /// made (the user was told) or went back to the user, unfinished.
  Future<bool> get settled {
    if (!isBusy) return Future.value(true);
    if (_settling case final settling?) return settling.future;
    final settling = _settling = Completer<bool>();
    void look() {
      final done = switch (picker.state.value) {
        PickerEditState$Idle() =>
          picker.notice.value is! EditNotice$NotFinished,
        PickerEditState$Open(endsItself: false) => false,
        _ => null,
      };
      if (done == null || settling.isCompleted) return;
      picker.state.removeListener(look);
      _settling = null;
      settling.complete(done);
    }

    picker.state.addListener(look);
    return settling.future;
  }

  /// The key the editor knows [item] by: the library's or the capture's own,
  /// and for an item picked as a file one after its id.
  static MediaKey keyOf(AttachItem item) => switch (item.source) {
    AttachSource$Library(:final assetId) => LibraryKeys.keyOf(
      LibraryAssetId(assetId),
    ),
    AttachSource$Captured(:final localKey) =>
      MediaKey.tryParse(localKey) ?? _fileKeyOf(item),
    AttachSource$File() ||
    AttachSource$Blob() ||
    AttachSource$Pasted() => _fileKeyOf(item),
  };

  static MediaKey _fileKeyOf(AttachItem item) =>
      LibraryKeys.libraryKeyOf(_assetOf(item));

  // A file as the editor reads an item. Its id is the attach item's, which no
  // library asset has.
  static LibraryAsset _assetOf(AttachItem item) => LibraryAsset(
    id: LibraryAssetId(item.id.value),
    kind: LibraryAssetKind.photo,
    name: item.facts.name,
    mimeType: item.facts.mimeType,
    byteSize: item.facts.byteSize,
  );

  /// [item] with its last edit on, or as it is when it has none.
  AttachItem edited(AttachItem item) => switch (_results[keyOf(item)]) {
    final result? => item.copyWith(
      edits: result.edits,
      derived: result.derived,
    ),
    null => item,
  };

  /// Whether [open] can edit [item]: a photo on this device that was picked
  /// as a file.
  bool canOpen(AttachItem item) =>
      item.kind == AttachKind.photo &&
      switch (item.source) {
        AttachSource$File() => true,
        _ => false,
      };

  /// Edits [item] in a route over [context], for a surface without the
  /// picker's viewer (the confirm box). Nothing happens while an edit is
  /// open. False when the photo is not there any more, which the caller tells
  /// the user on its surface; one that cannot be read the editor tells
  /// itself.
  Future<bool> open(BuildContext context, AttachItem item) async {
    if (_isDisposed || isBusy || !canOpen(item)) return true;
    _items[keyOf(item)] = item;
    await picker.open(context, _assetOf(item));
    return _isDisposed || picker.notice.value == null;
  }

  /// Forgets the edit of [item]: it was taken out of what is sent for good
  /// (its shot removed, its asset deleted, its place in the box emptied).
  void drop(AttachItem item) => dropKey(keyOf(item));

  /// As [drop], for the item under [key].
  void dropKey(MediaKey key) {
    if (_isDisposed) return;
    picker.drop(key);
    _items.remove(key);
  }

  Future<PickerEditSource> _originalOf(
    LibraryAsset asset,
    CancellationToken cancellation,
  ) async {
    final key = PickerCaptureKeys.keyOf(asset);
    final item = _items[key] ??= AttachPickerSelection.itemOf(asset);
    switch (item.source) {
      case AttachSource$File(:final path):
        if (!File(path).existsSync()) throw StateError('The file is gone.');
        return PickerEditSource(EditSource.file(path));
      case AttachSource$Captured():
        final file = switch (key) {
          final MediaKey$Local key => await capturedFile?.call(key),
          _ => null,
        };
        if (file == null) throw StateError('The capture is gone.');
        return PickerEditSource(
          EditSource.file(file.path),
          onRelease: () => unawaited(file.release()),
        );
      case AttachSource$Library():
        final library = this.library;
        if (library == null) throw StateError('There is no library.');
        return PickerEditSource.ofLibrary(library, asset, cancellation);
      case AttachSource$Blob() || AttachSource$Pasted():
        throw UnsupportedError('This source is not read here.');
    }
  }

  void _changed(MediaKey key, EditResult? result) {
    if (result == null) {
      _results.remove(key);
    } else {
      _results[key] = AttachEditResults.itemResultOf(result);
    }
    final item = _items[key];
    if (item == null) return;
    final wasSelected = selection.contains(item.id);
    if (wasSelected) {
      selection.update(
        item.id,
        (selected) =>
            result == null ? selected.withoutEdits() : edited(selected),
      );
    } else if (result != null) {
      // An edited photo is one the user means to send.
      final joining = edited(item.withoutEdits());
      if (selection.toggle(joining) case AttachToggle$Refused(:final reason)) {
        onRefused?.call(joining, reason);
      }
    }
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.attach,
      AttachEditOp.itemEdited,
      fields: () => {
        'result': result == null ? 'untouched' : 'edited',
        'selected': wasSelected,
      },
    );
  }

  /// Ends what is open without a result and lets the files go: those no
  /// draft and nothing sent names are deleted.
  Future<void> dispose() {
    if (_isDisposed) return Future.value();
    _isDisposed = true;
    picker.dispose();
    _settling?.complete(false);
    _settling = null;
    return _hold.dispose();
  }
}
