import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/files/attach_file_selection.dart';
import 'package:attach_sheet/src/files/intake_items.dart';
import 'package:attach_sheet/src/panel/attach_interaction.dart';
import 'package:attach_sheet/src/panel/attach_send_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The **Files page** without its widgets: a **file browser** joined to one
/// open's panel.
///
/// | The browser says | The page does |
/// | --- | --- |
/// | delivered | selects the picks and sends; a send refused leaves them selected and the browser picking |
/// | refused | raises the refusal, as every page does (`AttachSendController.refused`) |
/// | a level was lost, the system file picker did not open | raises [AttachInteraction.filesUnavailable] |
@internal
final class FilesSession {
  /// The browser of [source] over [panel]'s selection. Without a [gallery]
  /// level to show, the source's media library roots are left out.
  FilesSession({
    required this.panel,
    required FileSource source,
    required FileIntake intake,
    required IntakeItems items,
    required bool gallery,
    List<RecentFiles> recents = const [],
    FileSearchSource? search,
  }) : selection = AttachFileSelection(panel.selection, items: items) {
    browser = FileBrowserController(
      source: gallery ? source : _WithoutGallery(source),
      intake: intake,
      selection: selection,
      recents: recents,
      search: search,
      policy: panel.policy.fileBrowser,
      singleSelect: panel.selection.limits.singleSelect,
      onEvent: _heard,
    );
  }

  /// The open's panel.
  final AttachSendController panel;

  /// The open's attach selection, as the browser sees it.
  final AttachFileSelection selection;

  /// The browser.
  late final FileBrowserController browser;

  /// Whether the chat denies files: the page then shows the denial in place
  /// of the browser.
  bool get denied => panel.capabilities?.denies(AttachKind.file) ?? false;

  void _heard(FileBrowserEvent event) {
    switch (event) {
      case FileBrowserEvent$Delivered(:final picks):
        _send(picks);
      case FileBrowserEvent$Refused(:final pick, :final reason):
        _refused(pick, reason);
      case FileBrowserEvent$LevelLost() || FileBrowserEvent$SystemPickFailed():
        panel.host.interaction(const AttachInteraction.filesUnavailable());
      case FileBrowserEvent$SelectingChanged():
        break;
    }
  }

  void _send(List<FilePick> picks) {
    for (final pick in picks) {
      if (selection.contains(pick)) continue;
      if (selection.toggle(pick) case FileToggle$Refused(:final reason)) {
        _refused(pick, reason);
      }
    }
    if (!picks.any(selection.contains) || !panel.send()) {
      browser.resumePicking();
    }
  }

  void _refused(FilePick pick, FileRefusal reason) => panel.refused(
    selection.itemOf(pick),
    AttachFileSelection.attachRefusalOf(reason),
  );

  /// Closes the browser. The source stays the host's.
  void dispose() => browser.dispose();
}

/// A file source whose media library roots are not offered.
final class _WithoutGallery implements FileSource {
  const _WithoutGallery(this._source);

  final FileSource _source;

  @override
  Future<List<FileRoot>> roots() async => [
    for (final root in await _source.roots())
      if (root.reach is! FileReach$MediaLibrary) root,
  ];

  @override
  Listenable get rootsChanged => _source.rootsChanged;

  @override
  Listenable changesOf(FileRootId root) => _source.changesOf(root);

  @override
  FileRootAccess accessOf(FileRootId root) => _source.accessOf(root);

  @override
  Future<FileRootAccess> requestAccess(FileRootId root) =>
      _source.requestAccess(root);

  @override
  Future<FileLevelPage> page(
    FileRootId root,
    FolderPath path, {
    required int offset,
    required int limit,
    FileSort sort = FileSort.name,
  }) => _source.page(root, path, offset: offset, limit: limit, sort: sort);

  @override
  Future<void> dispose() => _source.dispose();
}
