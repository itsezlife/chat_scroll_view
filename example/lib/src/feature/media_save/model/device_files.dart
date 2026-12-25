import 'package:flutter/foundation.dart' show immutable;
import 'package:mpx_core/mpx_core.dart' show TrackedTransfers;
import 'package:mpx_library/mpx_library.dart' show FileOpener, MediaSaver;

/// How content leaves the app for the device: saved, shared and opened.
@immutable
final class DeviceFiles {
  /// The app's one saver and opener.
  const DeviceFiles({
    required this.saver,
    required this.localContent,
    required this.opener,
  });

  /// The one media saver: the chat's menus, the viewer and the debug panel
  /// save through it.
  final MediaSaver saver;

  /// Where a content's whole bytes are on the device, as [saver] reads them:
  /// the local sources (the user's outgoing items, the sent documents, the
  /// bundle) first, then the transfer engine, which also downloads what is
  /// not local. The file actions lease from it too. Null without an engine
  /// (a test's fake outbox).
  final TrackedTransfers? localContent;

  /// Opens a file with the system and shows a saved one in its folder.
  final FileOpener opener;
}
