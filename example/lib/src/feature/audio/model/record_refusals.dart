import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:mpx_core/mpx_core.dart';

/// Why a recording did not start, or could not go on, in words.
extension RecordRefusals on RecordRefusal {
  /// The words in [l10n] about a recording of [kind]; null where the chat said
  /// it already.
  String? text(AppLocalizations l10n, RecordKind kind) => switch (this) {
    RecordRefusal$NotAllowed() => null,
    RecordRefusal$Permission() => switch (kind) {
      RecordKind.voice => l10n.recordRefusedMicrophone,
      RecordKind.round => l10n.recordRefusedCamera,
    },
    RecordRefusal$Sound(:final reason) => switch (reason) {
      SoundRefusal.callInProgress => l10n.recordRefusedCall,
      SoundRefusal.microphoneTaken => l10n.recordRefusedTaken,
      SoundRefusal.activationFailed => l10n.recordRefusedFailed,
    },
    RecordRefusal$Speech() ||
    RecordRefusal$Failed() => l10n.recordRefusedFailed,
  };
}
