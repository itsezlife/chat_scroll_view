import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/files/intake_items.dart';
import 'package:attach_sheet/src/gallery/attach_picker_selection.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The **file browser**'s selection over the open's **attach selection**:
/// files, library picks and captures share one order, and what the browser
/// may pick is what the attach limits and the policy's cap take.
///
/// A file joins as a file or as audio, a library item as a file of its
/// original ([AttachItem.asFile]); one picked elsewhere as media keeps its
/// kind and shows as selected here too.
final class AttachFileSelection implements FileBrowserSelection {
  /// The browser's view of [selection]; [items] maps its files.
  const AttachFileSelection(this.selection, {required this.items});

  /// The open's attach selection.
  final AttachSelection selection;

  /// The files' attach items, shared with the send.
  final IntakeItems items;

  /// The attach item [pick] joins as.
  AttachItem itemOf(FilePick pick) => switch (pick) {
    FilePick$File(:final file) => items.itemOf(file, asMedia: false),
    FilePick$Asset(:final asset) => AttachPickerSelection.itemOf(
      asset,
    ).asFile(),
  };

  /// Everything selected, in the selection's order, so that a pick's place
  /// here is its order number. An item that is neither a file nor a library
  /// item (a capture) holds its place as a file no level lists.
  @override
  List<FilePick> get picks => List.unmodifiable(selection.items.map(_pickOf));

  @override
  bool get isEmpty => selection.isEmpty;

  @override
  bool contains(FilePick pick) => selection.contains(itemOf(pick).id);

  @override
  FileRefusal? refusalOf(FilePick pick) =>
      switch (selection.refusalOf(itemOf(pick))) {
        final reason? => _refusal(reason),
        null => null,
      };

  @override
  FileToggle toggle(FilePick pick) => switch (selection.toggle(itemOf(pick))) {
    AttachToggle$Selected() => const FileToggle.selected(),
    AttachToggle$Deselected() => const FileToggle.deselected(),
    AttachToggle$Refused(:final reason) => FileToggle.refused(_refusal(reason)),
  };

  @override
  void addListener(VoidCallback listener) =>
      selection.changes.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      selection.changes.removeListener(listener);

  FilePick _pickOf(AttachItem item) => switch (item.source) {
    AttachSource$Library(:final assetId) => FilePick.asset(
      LibraryAsset(
        id: LibraryAssetId(assetId),
        kind: (item.facts.mimeType ?? '').startsWith('video/')
            ? LibraryAssetKind.video
            : LibraryAssetKind.photo,
        mimeType: item.facts.mimeType,
        byteSize: item.facts.byteSize,
        name: item.facts.name,
      ),
    ),
    _ => FilePick.file(
      items.fileOf(item.id) ??
          IntakeFile(
            source: IntakeSource.path(item.id),
            name: item.facts.name ?? '',
            size: item.facts.byteSize ?? 0,
            mimeType: item.facts.mimeType,
          ),
    ),
  };

  static FileRefusal _refusal(AttachRefusal reason) => switch (reason) {
    AttachRefusal.capReached => FileRefusal.cap,
    AttachRefusal.kindNotAllowed => FileRefusal.filtered,
    AttachRefusal.fileTooLarge => FileRefusal.tooLarge,
    AttachRefusal.emptyFile => FileRefusal.empty,
  };

  /// The attach refusal behind the browser's [reason].
  static AttachRefusal attachRefusalOf(FileRefusal reason) => switch (reason) {
    FileRefusal.cap => AttachRefusal.capReached,
    FileRefusal.tooLarge => AttachRefusal.fileTooLarge,
    FileRefusal.empty || FileRefusal.unreadable => AttachRefusal.emptyFile,
    FileRefusal.filtered || FileRefusal.other => AttachRefusal.kindNotAllowed,
  };
}
