import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:message_media/message_media.dart' show MediaPlaybackRefusal;

/// Why a press on a voice, a round video or music did not play, in words.
extension SoundRefusals on MediaPlaybackRefusal {
  /// The words in [l10n].
  String text(AppLocalizations l10n) => switch (this) {
    MediaPlaybackRefusal.callActive => l10n.soundRefusedCall,
    MediaPlaybackRefusal.microphoneTaken => l10n.soundRefusedMicrophone,
    MediaPlaybackRefusal.activationFailed => l10n.soundRefusedFailed,
    MediaPlaybackRefusal.unplayable => l10n.soundRefusedUnplayable,
    MediaPlaybackRefusal.missing => l10n.soundRefusedMissing,
    MediaPlaybackRefusal.elsewhereOnly => l10n.soundRefusedElsewhere,
  };
}
