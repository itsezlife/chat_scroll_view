import 'dart:io' show File, FileSystemException;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/files/intake_items.dart';
import 'package:attach_sheet/src/gallery/attach_picker_selection.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// Whether a file can be opened for reading now.
typedef FileOpens = bool Function(IntakeFile file);

/// The **file browser**'s selection over the open's **attach selection**:
/// files, library picks and captures share one order, and what the browser
/// may pick is what the attach limits and the policy's cap take.
///
/// - A file joins as a file or as audio, a library item as a file of its
///   original ([AttachItem.asFile]); one picked elsewhere as media keeps its
///   kind and shows as selected here too.
/// - [picks] names the files, and the library items picked here. The rest (a
///   capture, a library item of another page) counts in [orderOf] and
///   [isEmpty] alone.
/// - The gate: a file that does not open is refused first
///   ([AttachRefusal.unreadable]), then the attach selection's own reasons.
///   A refusal is a [FileRefusal.host] of its [AttachRefusal].
final class AttachFileSelection implements FileBrowserSelection {
  /// The browser's view of [selection]; [items] maps its files, and [opens]
  /// checks one that is about to join ([opensOnDevice] by default).
  AttachFileSelection(
    this.selection, {
    required this.items,
    this.opens = opensOnDevice,
  });

  /// The open's attach selection.
  final AttachSelection selection;

  /// The files' attach items, shared with the send.
  final IntakeItems items;

  /// Whether a file can be read. Asked once or twice per attempt to pick it,
  /// never for a file that is only shown.
  final FileOpens opens;

  // The library items picked here: an attach item does not keep the asset it
  // came from.
  final Map<AttachItemId, LibraryAsset> _$assets = {};

  /// The attach item [pick] joins as.
  AttachItem itemOf(FilePick pick) => switch (pick) {
    FilePick$File(:final file) => items.itemOf(file, asMedia: false),
    FilePick$Asset(:final asset) => AttachPickerSelection.itemOf(
      asset,
    ).asFile(),
  };

  @override
  List<FilePick> get picks => List.unmodifiable(
    selection.items.map((item) => _pickOf(item.id)).nonNulls,
  );

  @override
  bool get isEmpty => selection.isEmpty;

  @override
  bool contains(FilePick pick) => selection.contains(itemOf(pick).id);

  @override
  int? orderOf(FilePick pick) => selection.orderOf(itemOf(pick).id);

  @override
  FileRefusal? refusalOf(FilePick pick) =>
      switch (_refusalOf(pick, itemOf(pick))) {
        final reason? => FileRefusal.host(reason),
        null => null,
      };

  @override
  FileToggle toggle(FilePick pick) {
    final item = itemOf(pick);
    if (_refusalOf(pick, item) case final reason?) {
      return FileToggle.refused(FileRefusal.host(reason));
    }
    // Before the toggle, which tells the listeners.
    if (pick case FilePick$Asset(:final asset)) _$assets[item.id] = asset;
    return switch (selection.toggle(item)) {
      AttachToggle$Selected() => const FileToggle.selected(),
      AttachToggle$Deselected() => const FileToggle.deselected(),
      AttachToggle$Refused(:final reason) => FileToggle.refused(
        FileRefusal.host(reason),
      ),
    };
  }

  @override
  void addListener(VoidCallback listener) =>
      selection.changes.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      selection.changes.removeListener(listener);

  AttachRefusal? _refusalOf(FilePick pick, AttachItem item) {
    if (selection.contains(item.id)) return null;
    if (pick case FilePick$File(:final file) when !opens(file)) {
      return AttachRefusal.unreadable;
    }
    return selection.refusalOf(item);
  }

  FilePick? _pickOf(AttachItemId id) =>
      switch ((items.fileOf(id), _$assets[id])) {
        (final file?, _) => FilePick.file(file),
        (_, final asset?) => FilePick.asset(asset),
        _ => null,
      };

  /// The attach refusal behind the browser's [reason]: the one this selection
  /// gave, or the browser's own by its name.
  static AttachRefusal attachRefusalOf(FileRefusal reason) => switch (reason) {
    FileRefusal$Host(reason: final AttachRefusal reason) => reason,
    FileRefusal$Unreadable() => AttachRefusal.unreadable,
    FileRefusal$Filtered() => AttachRefusal.kindNotAllowed,
    FileRefusal$Empty() => AttachRefusal.emptyFile,
    FileRefusal$TooLarge() => AttachRefusal.fileTooLarge,
    FileRefusal$Cap() => AttachRefusal.capReached,
    FileRefusal$Host() => throw ArgumentError.value(
      reason,
      'reason',
      'not a refusal of the attach selection',
    ),
  };

  /// Opens [file] on the device and closes it again. A file behind a handle
  /// of the platform's (a browser's) was given to be read, so it opens.
  static bool opensOnDevice(IntakeFile file) {
    switch (file.source) {
      case IntakeSource$Path(:final path):
        try {
          File(path).openSync().closeSync();
          return true;
        } on FileSystemException {
          // The answer itself: gone, or not this app's to read.
          return false;
        }
      case IntakeSource$Blob():
        return true;
    }
  }
}
