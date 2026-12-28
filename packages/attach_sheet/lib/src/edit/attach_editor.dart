import 'dart:async';
import 'dart:io' show File;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/debug/attach_edit_op.dart';
import 'package:attach_sheet/src/edit/attach_edit_files.dart';
import 'package:attach_sheet/src/edit/attach_edit_results.dart';
import 'package:attach_sheet/src/edit/attach_originals.dart';
import 'package:attach_sheet/src/edit/attach_video_editing.dart';
import 'package:attach_sheet/src/gallery/attach_picker_selection.dart';
import 'package:attach_sheet/src/prepare/attach_preparation.dart';
import 'package:content_model/content_model.dart'
    show ChatDiagnostics, ChatEventCategory, ChatEventLevel;
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The **attach editor**: the editor of one open of the picker, bound to the
/// open's attach selection. Photos always, videos where the host gives it
/// [video].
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
/// ## Videos
///
/// A video's edit is applied while it is prepared to be sent, so its item has
/// the recipe, the files that go with it and what will come of it: the size,
/// the length, the most bytes. One that would be over the selection's file
/// size limit keeps its edit, and the panel's send refuses it.
///
/// A photo with something moving over it becomes a video the same way, and is
/// an animation from then on. Where the host edits no videos, or the selection
/// takes no animations, what moves stands still in it instead ([onMotionLost]).
///
/// ## Sending and closing
///
/// An accepted edit takes a moment to become a file, and so does what was
/// changed of the video on the viewer's page. Whoever sends or closes waits
/// for [settled] first; the panel's send and the sheet's dismiss do.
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
  /// [skin] carries the host's words and look; without one the editor has the
  /// preset of the platform it opens on. [slots] has the host's content; the
  /// rest is the editor's own (`PickerEditor`). A text starts as [textLook]
  /// says; without one, as the preset does, in the colour the last text had.
  AttachEditor({
    required this.selection,
    required AttachEditFiles files,
    required PixelEncoder encoder,
    Future<Set<EditFile>> Function()? drafted,
    this.library,
    this.capturedFile,
    this.video,
    this.onRefused,
    this.onUnfinished,
    this.onMotionLost,
    this.onDisposed,
    this.lostEdits = 0,
    EditSkin? skin,
    EditSlots slots = const EditSlots(),
    EditPolicy Function(EditPolicy preset)? policy,
    EntityPicture? entityPicture,
    EditorMemory? memory,
    EntityTextLook? textLook,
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
    _make = () =>
        PickerEditor(
            sourceOf: _originalOf,
            videoOf: video == null ? null : _videoOf,
            excerpts: video?.excerpts,
            files: _hold,
            encoder: encoder,
            scenario: EditScenario.attach.copyWith(
              limits: EditScenario.attach.limits.copyWith(
                uploadLimit: selection.limits.fileSizeLimit,
                photoMoves:
                    video != null &&
                    selection.limits.allows(AttachKind.animation),
              ),
            ),
            skin: skin,
            slots: slots,
            policy: (preset) => _allowed(policy?.call(preset) ?? preset),
            entityPicture: entityPicture,
            memory: memory,
            textLook: textLook,
            results: results,
            onChanged: _changed,
          )
          ..desk.addListener(_onDesk)
          ..notice.addListener(_onNotice);
  }

  EditPolicy _allowed(EditPolicy policy) => video?.allowsCover ?? true
      ? policy
      : policy.copyWith(turnedOff: {...policy.turnedOff, EditTool.cover});

  /// The open's selection.
  final AttachSelection selection;

  /// The device library; null when nothing comes from one.
  final MediaLibrary? library;

  /// Leases a capture's file; null when there are no captures.
  final CapturedFileOf? capturedFile;

  late final AttachOriginals _originals = AttachOriginals(
    library: library,
    capturedFile: capturedFile,
  );

  /// What videos are edited with; null where they go as they are.
  final AttachVideoEditing? video;

  /// Told an edited item the selection would not take, and why.
  void Function(AttachItem item, AttachRefusal reason)? onRefused;

  /// Told that a change was not kept once its page was gone, one that could
  /// not be saved or was made in a tool still open: the item has the edit
  /// before it.
  VoidCallback? onUnfinished;

  /// Told that something the user saw moving is not in an edit made through
  /// [open] as it was; the editor is closed by then. The picker's viewer says
  /// so itself.
  void Function(MotionLoss loss)? onMotionLost;

  /// How many items of the restored draft came back without their edits
  /// (`AttachDraftSession.read`). The sheet and the box tell the host once
  /// they are open.
  final int lostEdits;

  /// Called once the editor is gone with its surfaces: what the host gave it
  /// for this open (the text's panel, the content's renderers) may go too.
  final VoidCallback? onDisposed;

  late final PickerEditor Function() _make;

  /// The editor the library picker's surfaces take. Made when it is first
  /// asked for, with the selection's limits as they are then: a chat's rights
  /// narrow them once the open begins.
  late final PickerEditor picker = _make();

  late final AttachEditHold _hold;

  // The items the editor was opened on, as they were picked.
  final Map<MediaKey, AttachItem> _items = {};
  final Map<MediaKey, AttachItemResult> _results = {};
  final Map<MediaKey, AttachVideoSource> _sources = {};
  // The video on the page, and those that left it and are not closed yet.
  PickerVideoDesk? _desk;
  final Set<PickerVideoDesk> _leaving = {};
  int _unfinished = 0;
  Completer<bool>? _settling;
  bool _isDisposed = false;

  /// Whether an edit is open, or accepted and not yet a file.
  bool get isBusy => !_isDisposed && (!_isIdle || _isUnsaved);

  bool get _isIdle => switch (picker.state.value) {
    PickerEditState$Idle() => true,
    _ => false,
  };

  bool get _isUnsaved =>
      (picker.desk.value?.isUnsaved ?? false) || _leaving.isNotEmpty;

  // The page that lost what was done in a tool goes with its own word of it.
  void _onNotice() {
    if (picker.notice.value case EditNotice$NotFinished(
      error: EditLeftOpen(),
    )) {
      onUnfinished?.call();
    }
  }

  // Within the change of the page, before the last video is let go.
  void _onDesk() {
    final last = _desk;
    _desk = picker.desk.value;
    if (last == null || !last.isOpen || !_leaving.add(last)) return;
    final session = last.session!;
    final wanted = last.isUnsaved ? session.recipe.value : null;
    final step = session.video!.chosenStep;
    unawaited(
      last.closed.then((_) {
        _leaving.remove(last);
        // Dropped with its item, there is nothing to miss.
        if (_isDisposed || wanted == null || !_items.containsKey(last.key)) {
          return;
        }
        // Whatever it was, the last of it is on the item or is lost.
        final result = picker.results.value[last.key];
        final isKept = switch (result) {
          null => wanted.isEmpty && step == null,
          EditResult(:final recipe, :final settings) =>
            recipe == wanted && (step == null || settings.videoStep == step),
        };
        if (isKept) return;
        _unfinished++;
        onUnfinished?.call();
      }),
    );
  }

  /// Completes once nothing is under way, at once when nothing is: true when
  /// every accepted edit is on its item, false when the last one could not be
  /// made (the user was told) or went back to the user, unfinished.
  Future<bool> get settled {
    if (!isBusy) return Future.value(true);
    if (_settling case final settling?) return settling.future;
    final settling = _settling = Completer<bool>();
    unawaited(
      _settle().then((finished) {
        _settling = null;
        if (!settling.isCompleted) settling.complete(finished);
      }),
    );
    return settling.future;
  }

  Future<bool> _settle() async {
    final unfinished = _unfinished;
    if (!await _idle()) return false;
    await Future.wait([
      picker.settled,
      for (final desk in _leaving) desk.closed,
    ]);
    // A video still unsaved could not be: the user was told.
    return !_isDisposed &&
        _unfinished == unfinished &&
        !(picker.desk.value?.isUnsaved ?? false);
  }

  Future<bool> _idle() {
    if (_isIdle) return Future.value(true);
    final idle = Completer<bool>();
    void look() {
      final done = switch (picker.state.value) {
        PickerEditState$Idle() =>
          picker.notice.value is! EditNotice$NotFinished,
        PickerEditState$Open(endsItself: false) => false,
        _ => null,
      };
      if (done == null || idle.isCompleted) return;
      picker.state.removeListener(look);
      idle.complete(done);
    }

    picker.state.addListener(look);
    return idle.future;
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
    kind: item.kind == AttachKind.video
        ? LibraryAssetKind.video
        : LibraryAssetKind.photo,
    dimensions: switch (item.facts.dimensions) {
      final size? => MediaDimensions(size.width, size.height),
      null => null,
    },
    duration: item.facts.duration,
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
  /// as a file, or a video where the host edits those.
  bool canOpen(AttachItem item) =>
      switch (item.kind) {
        AttachKind.photo => true,
        AttachKind.video => video?.files != null,
        _ => false,
      } &&
      switch (item.source) {
        AttachSource$File() => true,
        _ => false,
      };

  /// Edits [item] in a route over [context], for a surface without the
  /// picker's viewer (the confirm box). Nothing happens while an edit is
  /// open. False when the item is not there any more, which the caller tells
  /// the user on its surface; one that cannot be read the editor tells
  /// itself.
  Future<bool> open(BuildContext context, AttachItem item) async {
    if (_isDisposed || isBusy || !canOpen(item)) return true;
    _items[keyOf(item)] = item;
    await picker.open(context, _assetOf(item));
    if (_isDisposed) return true;
    switch (picker.notice.value) {
      case EditNotice$MotionLost(:final loss):
        onMotionLost?.call(loss);
        return true;
      case final notice:
        return notice == null;
    }
  }

  /// Forgets the edit of [item]: it was taken out of what is sent for good
  /// (its shot removed, its asset deleted, its place in the box emptied).
  void drop(AttachItem item) => dropKey(keyOf(item));

  /// As [drop], for the item under [key].
  void dropKey(MediaKey key) {
    if (_isDisposed) return;
    picker.drop(key);
    // A video on the page stays there, as it was picked.
    if (picker.desk.value?.key != key) _items.remove(key);
  }

  Future<PickerEditSource> _originalOf(
    LibraryAsset asset,
    CancellationToken cancellation,
  ) async {
    final original = await _lease(asset, cancellation);
    return PickerEditSource(
      EditSource.file(original.path),
      onRelease: original.release,
    );
  }

  Future<PickerEditVideo> _videoOf(
    LibraryAsset asset,
    CancellationToken cancellation, {
    required bool effects,
  }) async {
    final AttachVideoEditing(:players, :probe, :files) = video!;
    final key = PickerCaptureKeys.keyOf(asset);
    final original = await _lease(asset, cancellation);
    VoidCallback? unlend;
    try {
      final read = await probe(original.path);
      final bytes = asset.byteSize ?? await File(original.path).length();
      if (_items[key]?.source case AttachSource$File(:final path)) {
        unlend = files?.lend(key, path);
      }
      final pool = players();
      final surface = PlayerVideoSurface(
        pool: pool,
        key: key,
        effects: effects,
      );
      _sources[key] = (video: read, byteSize: bytes);
      return PickerEditVideo(
        surface: surface,
        source: read,
        sourceBytes: bytes,
        path: original.path,
        players: pool,
        onRelease: () {
          surface.release();
          unlend?.call();
          original.release();
        },
      );
    } on Object {
      unlend?.call();
      original.release();
      rethrow;
    }
  }

  // The untouched original of [asset], held until its release.
  Future<({String path, VoidCallback release})> _lease(
    LibraryAsset asset,
    CancellationToken cancellation,
  ) async {
    final key = PickerCaptureKeys.keyOf(asset);
    final item = _items[key] ??= AttachPickerSelection.itemOf(asset);
    return _originals.leaseOf(item, cancellation: cancellation);
  }

  void _changed(MediaKey key, EditResult? result) {
    if (result == null) {
      _results.remove(key);
    } else {
      _results[key] = AttachEditResults.itemResultOf(
        result,
        source: _sources[key],
      );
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
      // An edited item is one the user means to send.
      final joining = edited(item.withoutEdits());
      if (selection.toggle(joining) case AttachToggle$Refused(:final reason)
          when reason != AttachRefusal.fileTooLarge ||
              !_sources.containsKey(key)) {
        // A video's own controls say that it is too large, at each change.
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
    onDisposed?.call();
    return _hold.dispose();
  }
}
