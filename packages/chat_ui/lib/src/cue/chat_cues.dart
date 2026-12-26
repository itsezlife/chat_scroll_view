import 'dart:async';

import 'package:chat_ui/src/cue/chat_cue_policy.dart';
import 'package:chat_ui/src/cue/notice_vibration.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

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
  ///
  /// [tones] has the files of the tones the user chose; without it a notice
  /// plays the default sound. [vibration] is the user's own choice of how a
  /// notice vibrates, null in it for not at all; without it [policy] says.
  /// [isRingerSilent] is for a vibration that waits for that; a host that
  /// cannot tell leaves it out, and such a vibration is not felt. Both are
  /// asked as a notice plays.
  const ChatCues({
    required this.policy,
    this.tones,
    ValueGetter<NoticeVibration?>? vibration,
    ValueGetter<bool>? isRingerSilent,
    ChromeCues? door,
  }) : _vibration = vibration,
       _isRingerSilent = isRingerSilent,
       _door = door;

  /// Which moments there are.
  final ChatCuePolicy policy;

  /// Where the file of a chosen tone is looked up, or null.
  final ToneCatalog? tones;
  final ValueGetter<NoticeVibration?>? _vibration;
  final ValueGetter<bool>? _isRingerSilent;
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

  /// Plays what [alert] asks the app to play: a tone from its file when that
  /// is here, else the default sound. Its vibration waits for no file. Gives what is left of it
  /// for others to draw: a banner with no sound and no vibration, or
  /// [NoticeAlert.none].
  NoticeAlert alert(NoticeAlert alert) {
    switch (alert) {
      case NoticeAlert$InChat():
        _raise(policy.received);
        return const NoticeAlert.none();
      case NoticeAlert$InApp(:final sound, :final vibrate):
        _notice(sound, vibrate: vibrate);
        return const NoticeAlert.none();
      case NoticeAlert$Banner(:final notice, :final sound, :final vibrate):
        _notice(sound, vibrate: vibrate);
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
    _notice(alert.sound, vibrate: false);
    return NoticeAlert.inApp(
      sound: const NoticeSound.none(),
      vibrate: alert.vibrate,
      preview: alert.preview,
    );
  }

  void _notice(NoticeSound sound, {required bool vibrate}) {
    final moment = policy.notice;
    if (moment == null) return;
    final vibration = vibrate ? _vibrationNow : null;
    // Only a tone has a file to look up; all else plays now, in one.
    final tones = sound is NoticeSound$Tone && !sound.isSilent
        ? this.tones
        : null;
    _raise(
      moment,
      sound: tones == null && !sound.isSilent,
      haptic: vibration != null,
      volume: sound.volume,
      pattern: vibration?.pattern,
    );
    if (tones != null) unawaited(_tone(moment, sound, tones));
  }

  Future<void> _tone(
    ChromeMoment moment,
    NoticeSound sound,
    ToneCatalog tones,
  ) async {
    switch (await PlayableNoticeSound.of(sound, tones)) {
      case PlayableNoticeSound$Silence():
        return;
      case PlayableNoticeSound$Standard(:final volume):
        _raise(moment, haptic: false, volume: volume);
      case PlayableNoticeSound$File(:final uri, :final volume):
        _raise(moment, haptic: false, sample: uri, volume: volume);
    }
  }

  NoticeVibration? get _vibrationNow {
    final chosen = switch (_vibration) {
      final vibration? => vibration(),
      null => policy.vibration,
    };
    if (chosen == null || !chosen.onlyWhenRingerSilent) return chosen;
    return (_isRingerSilent?.call() ?? false) ? chosen : null;
  }

  void _raise(
    ChromeMoment? moment, {
    bool sound = true,
    bool haptic = true,
    double? volume,
    Uri? sample,
    ChromeHapticPattern? pattern,
  }) {
    if (moment == null || !(sound || haptic)) return;
    (_door ?? ChromeCues.bound).raise(
      moment,
      sound: sound,
      haptic: haptic,
      volume: volume ?? 1,
      sample: sample,
      pattern: pattern,
    );
  }
}
