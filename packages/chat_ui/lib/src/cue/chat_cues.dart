import 'package:chat_ui/src/cue/chat_cue_policy.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';

/// What a chat's messages sound and feel like, through the cue door: a sent
/// one, one that arrives in the open chat, a notice of another chat.
///
/// Whether a message makes a sound at all is decided before: by the server's
/// confirmation for a sent one, by the notification model for the others.
/// Here that decision becomes a [ChromeMoment] of [policy], and the door's
/// table gives it a sound and a haptic.
final class ChatCues {
  /// The cues by [policy], through [door]; without one, through the door
  /// that is bound as each plays.
  const ChatCues({required this.policy, ChromeCues? door}) : _door = door;

  /// Which moments there are.
  final ChatCuePolicy policy;
  final ChromeCues? _door;

  /// The server confirmed a message of the user's, an album as one. Call it
  /// from the outbox's `onSent`, never as the message is handed in.
  ///
  /// [isOpen]: its chat is the one on screen. [isSilent]: it was sent
  /// without a sound for the others.
  void sent({required bool isOpen, bool isSilent = false}) {
    if (!isOpen && !policy.ticksOutsideChat) return;
    if (isSilent && !policy.ticksSilentSends) return;
    _raise(policy.sent);
  }

  /// Plays what [alert] asks the app to play, and gives what is left of it
  /// for others to draw: a banner with no sound and no vibration, or
  /// [NoticeAlert.none].
  NoticeAlert alert(NoticeAlert alert) {
    switch (alert) {
      case NoticeAlert$InChat():
        _raise(policy.received);
        return const NoticeAlert.none();
      case NoticeAlert$InApp(:final sound, :final vibrate):
        _raise(policy.notice, sound: !sound.isSilent, haptic: vibrate);
        return const NoticeAlert.none();
      case NoticeAlert$Banner(:final notice, :final sound, :final vibrate):
        _raise(policy.notice, sound: !sound.isSilent, haptic: vibrate);
        return NoticeAlert.banner(
          notice,
          sound: const NoticeSound.none(),
          vibrate: false,
        );
      case NoticeAlert$None() || NoticeAlert$System():
        return alert;
    }
  }

  /// The same of a notification that the system posts with [alert]: by
  /// [ChatCuePolicy.playsPostedNotices] its sound is played here and left out
  /// of the notification. Its vibration stays the notification's.
  NoticeAlert posted(NoticeAlert alert) {
    if (!policy.playsPostedNotices) return alert;
    if (alert is! NoticeAlert$InApp || alert.sound.isSilent) return alert;
    _raise(policy.notice, haptic: false);
    return NoticeAlert.inApp(
      sound: const NoticeSound.none(),
      vibrate: alert.vibrate,
      preview: alert.preview,
    );
  }

  void _raise(ChromeMoment? moment, {bool sound = true, bool haptic = true}) {
    if (moment == null || !(sound || haptic)) return;
    (_door ?? ChromeCues.bound).raise(moment, sound: sound, haptic: haptic);
  }
}
