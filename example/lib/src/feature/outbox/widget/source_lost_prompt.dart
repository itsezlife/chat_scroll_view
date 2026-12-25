import 'package:chat_scroll_view_example/src/common/strings/demo_chrome_strings.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/widgets.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// What is gone of an item that failed for its source.
enum LostSource {
  /// The file it was picked as.
  file,

  /// The edited photo, which cannot be made again: another photo goes as it
  /// is picked.
  edit,

  /// The same, asked again: what the user picked was no photo.
  notAPhoto,
}

/// Asks the user for the source of [item] again, telling what is [lost]; null
/// when they gave none.
typedef AskForLostSource =
    Future<SourceBytes?> Function(MediaItemId item, LostSource lost);

/// Asks the user for a file again when a failed message's upload source is
/// gone (`failed(sourceLost)`: a web page reloaded over its copy limit, or an
/// edited photo that cannot be made again), for the outbox's retry with it
/// (`DemoOutboxChat.retry`'s `askForSource`).
///
/// A chrome alert says why, and its action opens the system file dialog; the
/// picked file is the item's new source.
abstract final class SourceLostPrompt {
  /// Asks over [context] and picks through [intake]; null when the user
  /// cancelled either. The prompt says what is [lost].
  static Future<SourceBytes?> ask(
    BuildContext context, {
    required FileIntake intake,
    LostSource lost = LostSource.file,
  }) async {
    final pick = await ChromeAlert.show(
      context,
      title: switch (lost) {
        LostSource.file => DemoTransferStrings.sourceLostTitle,
        LostSource.edit => DemoTransferStrings.editLostTitle,
        LostSource.notAPhoto => DemoTransferStrings.notAPhotoTitle,
      },
      message: switch (lost) {
        LostSource.file => DemoTransferStrings.sourceLostMessage,
        LostSource.edit => DemoTransferStrings.editLostMessage,
        LostSource.notAPhoto => DemoTransferStrings.notAPhotoMessage,
      },
      confirm: switch (lost) {
        LostSource.file => DemoTransferStrings.pickFile,
        LostSource.edit ||
        LostSource.notAPhoto => DemoTransferStrings.pickPhoto,
      },
      cancel: DemoTransferStrings.cancel,
      destructive: false,
    );
    if (pick != true) return null;
    final files = await intake.pickFiles(
      filter: switch (lost) {
        LostSource.file => IntakeFilter.allFiles,
        LostSource.edit || LostSource.notAPhoto => IntakeFilter.images,
      },
      multiple: false,
    );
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
