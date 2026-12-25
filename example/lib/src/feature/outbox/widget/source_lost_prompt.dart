import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/lost_source.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// Asks the user for a file again when a failed message's upload source is
/// gone (`failed(sourceLost)`: a web page reloaded over its copy limit, or an
/// edited photo that cannot be made again), for the outbox's retry with it
/// (`OutboxChat.retry`'s `askForSource`).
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
    final l10n = context.l10n;
    final pick = await ChromeAlert.show(
      context,
      title: switch (lost) {
        LostSource.file => l10n.sourceLostTitle,
        LostSource.edit => l10n.editLostTitle,
        LostSource.notAPhoto => l10n.notAPhotoTitle,
      },
      message: switch (lost) {
        LostSource.file => l10n.sourceLostMessage,
        LostSource.edit => l10n.editLostMessage,
        LostSource.notAPhoto => l10n.notAPhotoMessage,
      },
      confirm: switch (lost) {
        LostSource.file => l10n.sourceLostPickFile,
        LostSource.edit || LostSource.notAPhoto => l10n.sourceLostPickPhoto,
      },
      cancel: l10n.sourceLostCancel,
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
