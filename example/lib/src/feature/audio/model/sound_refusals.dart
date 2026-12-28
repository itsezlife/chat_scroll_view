import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_ui/chat_ui.dart'
    show ViewOnceKind, ViewOnceRefusal, ViewOnceRequest;
import 'package:message_media/message_media.dart' show MediaPlaybackRefusal;

/// Why what is played once did not play, in words.
extension OnceRefusals on ViewOnceRefusal {
  /// The words in [l10n] of [request].
  String text(AppLocalizations l10n, ViewOnceRequest request) => switch (this) {
    ViewOnceRefusal.elsewhereOnly => switch (request.kind) {
      ViewOnceKind.voice => l10n.viewOnceVoiceElsewhere(request.peerName),
      ViewOnceKind.round => l10n.viewOnceRoundElsewhere(request.peerName),
      ViewOnceKind.photo => l10n.viewOncePhotoElsewhere(request.peerName),
      ViewOnceKind.video => l10n.viewOnceVideoElsewhere(request.peerName),
    },
    ViewOnceRefusal.soundOff => l10n.viewOnceSoundOff,
    ViewOnceRefusal.screenRecorded => l10n.viewOnceScreenRecorded,
    ViewOnceRefusal.callActive => l10n.soundRefusedCall,
    ViewOnceRefusal.microphoneTaken => l10n.soundRefusedMicrophone,
    ViewOnceRefusal.activationFailed => l10n.soundRefusedFailed,
    ViewOnceRefusal.unplayable => l10n.soundRefusedUnplayable,
  };
}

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
