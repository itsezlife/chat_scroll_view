import 'package:content_model/content_model.dart'
    show AppliedEdit, ContentLibrary, LibraryEdit$InstallPack, LibraryPackEdit;
import 'package:panel_pages/panel_pages.dart' show PackEditRequest;

/// Edits of the user's packs, applied together: one button's worth, answered
/// by one bulletin. How each is held for its Undo is decided here, for the
/// pack sheets and the panel alike.
abstract final class PackEdits {
  /// The library's undo window of a removal or an archiving: only a guard
  /// (ADR 045, *Undo window*). The bulletin ends the window, committing the
  /// edits when it leaves by anything but Undo; this is comfortably longer
  /// than the bulletin can stay (its timeout and a press that holds it).
  static const Duration undoGuard = Duration(seconds: 30);

  // Nothing shows Undo for it: the window of the bulletin.
  static const Duration _aloneWindow = Duration(milliseconds: 2750);

  /// Whether [requests] take packs away (a removal or an archiving).
  static bool takesAway(List<PackEditRequest> requests) => switch (requests) {
    [(edit: LibraryEdit$InstallPack(), pack: _), ...] || [] => false,
    _ => true,
  };

  /// Applies [requests] (at least one) to [library]. A removal is held for
  /// its Undo while [undoable]; without anything to show one it is done at
  /// once, as an addition is.
  static AppliedPackEdits apply(
    ContentLibrary library,
    List<PackEditRequest> requests, {
    required bool undoable,
  }) {
    final held = undoable && takesAway(requests);
    return AppliedPackEdits._(requests, [
      for (final request in requests)
        library.apply(
          request.edit,
          undoWindow: held ? undoGuard : Duration.zero,
        ),
    ]);
  }

  /// Applies [edit] of a pack nothing describes, with no bulletin to name
  /// it: a removal still keeps its undo window.
  static AppliedEdit applyAlone(ContentLibrary library, LibraryPackEdit edit) =>
      library.apply(
        edit,
        undoWindow: switch (edit) {
          LibraryEdit$InstallPack() => Duration.zero,
          _ => _aloneWindow,
        },
      );
}

/// Pack edits the library took, with the way back.
final class AppliedPackEdits {
  AppliedPackEdits._(this.requests, this._applied);

  /// The edits, each with its pack.
  final List<PackEditRequest> requests;

  final List<AppliedEdit> _applied;

  /// Whether they took packs away, which Undo takes back.
  bool get takesAway => PackEdits.takesAway(requests);

  /// Takes the edits back, each pack to its own place: the library replays
  /// the edits still in their window.
  void undo() {
    for (final edit in _applied.reversed) {
      edit.undo();
    }
  }

  /// Makes the edits final. One already undone stays undone.
  void commit() {
    for (final edit in _applied) {
      edit.commit();
    }
  }
}
