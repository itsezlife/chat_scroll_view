import 'package:chat_scroll_view_example/src/common/strings/demo_chrome_strings.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// Asks the user for a file again when a failed message's upload source is
/// gone (`failed(sourceLost)`: a web page reloaded over its copy limit),
/// for the outbox's retry with it (`DemoOutboxChat.retry`'s
/// `askForSource`).
///
/// A chrome alert says why, and its action opens the system file dialog; the
/// picked file is the item's new source.
abstract final class SourceLostPrompt {
  /// Asks over [context] and picks through [intake]; null when the user
  /// cancelled either.
  static Future<SourceBytes?> ask(
    BuildContext context, {
    required FileIntake intake,
  }) async {
    final pick = await ChromeAlert.show(
      context,
      title: DemoTransferStrings.sourceLostTitle,
      message: DemoTransferStrings.sourceLostMessage,
      confirm: DemoTransferStrings.pickFile,
      cancel: DemoTransferStrings.cancel,
      destructive: false,
    );
    if (pick != true) return null;
    final files = await intake.pickFiles(multiple: false);
    if (files.isEmpty) return null;
    return sourceOf(files.single);
  }

  /// The upload source of [file]: a file on this device, or the page's
  /// blob on the web.
  static SourceBytes sourceOf(IntakeFile file) => switch (file.source) {
    IntakeSource$Path(:final path) => SourceBytes.file(path, size: file.size),
    IntakeSource$Blob(:final handle) => SourceBytes.blob(handle),
  };
}
