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
    FileOpens opens = AttachFileSelection.opensOnDevice,
    List<RecentFiles> recents = const [],
    FileSearchSource? search,
  }) : selection = AttachFileSelection(
         panel.selection,
         items: items,
         opens: opens,
       ) {
    browser = FileBrowserController(
      source: source,
      intake: intake,
      selection: selection,
      offersRoot: gallery ? null : _isNotGallery,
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

  static bool _isNotGallery(FileRoot root) => switch (root.reach) {
    FileReach$MediaLibrary() => false,
    FileReach$Walked() || FileReach$SystemPicker() => true,
  };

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
