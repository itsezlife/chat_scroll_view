import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/cue_settings.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/notice_previews.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/chat_moments.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/sound_platform_target.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_ui/chat_ui.dart' show ChatCuePolicy, ChatCues, ChatUiCues;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show NoticeActivity, NotificationSettings, ToneCatalog;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart'
    show RaiseDetector, SoundArbiter, SoundPlatform;
import 'package:mpx_player/mpx_player.dart' show PlaybackVolumeKeys;

/// The app's sound: the one owner of what sounds and records, and the door
/// its short sounds and haptics go through.
///
/// | Who asks | Sound is heard | Haptic is felt |
/// | --- | --- | --- |
/// | a message sent, or received in the open chat | [settings]' sounds and the "in-chat sounds" of the notification settings | [settings]' haptics |
/// | a notice, a recording | [settings]' sounds | [settings]' haptics |
///
/// What a notice may do is the notification settings' before it comes here.
final class AppAudio {
  /// The app's sound on [platform] under [arbiter], its cues played by [sink] as far as
  /// [settings] allow. [vibrates]: whether this device has haptics.
  AppAudio({
    required this.platform,
    required this.arbiter,
    required ChromeCueSink sink,
    required this.settings,
    required this.previews,
    required this.vibrates,
    this.ear,
    this.volumeKeys,
    this.isRingerSilent,
  }) {
    door = ChromeCues(
      table: ChatMoments.over(
        ChromeCueTable.forPlatform(platform.target, web: platform.isWeb),
      ),
      sink: ChatUiCues.gate(
        sink,
        settings: () => _noticeSettings,
        sounds: () => settings.sounds,
        haptics: () => settings.haptics,
      ),
      isRecording: () => arbiter.microphoneRecords,
    );
    cues = ChatCues(
      policy: ChatCuePolicy.forPlatform(platform.target, web: platform.isWeb),
      door: door,
    );
  }

  /// The cues of the account's notices, with the [tones] the user chose from.
  ChatCues noticeCues(ToneCatalog tones) => ChatCues(
    policy: cues.policy,
    tones: tones,
    vibration: () => settings.vibration.vibrationOver(cues.policy.vibration),
    isRingerSilent: isRingerSilent,
    door: door,
  );

  /// Who sounds and who records. Every player and recorder of the app files
  /// its claims with this one.
  final SoundArbiter arbiter;

  /// Whose rules the sound follows.
  final SoundPlatform platform;

  /// The user's switches.
  final CueSettings settings;

  /// Plays the sound the user is choosing for notices.
  final NoticePreviews previews;

  /// Whether this device has haptics.
  final bool vibrates;

  /// Tells that the phone is at the ear; the arbiter's. Null without an
  /// earpiece.
  final RaiseDetector? ear;

  /// The presses of the volume keys; null where an app gets none.
  final PlaybackVolumeKeys? volumeKeys;

  /// Whether the device's ringer makes no sound now; null where the device
  /// does not tell.
  final ValueGetter<bool>? isRingerSilent;

  /// The cue door of the app.
  late final ChromeCues door;

  /// The chat's moments, raised through [door].
  late final ChatCues cues;

  // The composition reaches the sound before the notifications: a video or an
  // earlier run's send may need it first.
  NotificationsGroup$Synced? _$notifications;

  NotificationSettings get _noticeSettings =>
      _$notifications?.settings.value.value ?? const NotificationSettings();

  /// What no notice may sound over. The app makes no calls.
  NoticeActivity get activity =>
      NoticeActivity(isRecording: arbiter.microphoneRecords);

  /// Reads the open chat and its settings from [notifications] from now on.
  ///
  /// Without a synced account there are no message notices, and no chat counts
  /// as the one on screen.
  void follow(NotificationsGroup notifications) =>
      _$notifications = switch (notifications) {
        final NotificationsGroup$Synced synced => synced,
        NotificationsGroup$Unsynced() => null,
      };

  /// The server confirmed the user's message in [chat].
  void messageSent(ChatId chat) => cues.sent(
    isOpen: _$notifications?.messages.visibleChat.value.value == chat,
  );
}
