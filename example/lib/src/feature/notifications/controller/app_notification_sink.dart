import 'package:chat_ui/chat_ui.dart' show InAppNoticeController;
import 'package:content_model/content_model.dart';
import 'package:flutter/services.dart'
    show HapticFeedback, SystemSound, SystemSoundType;

/// The app's notification sink: the platform's notifications ([platform])
/// draw the board, the badge and the user's answers; the alerts with no
/// notification of their own are the app's ([alert]): the in-app banner
/// ([banner]), the in-app sound and vibration, the open chat's sound.
final class AppNotificationSink implements NotificationSink {
  /// The [platform]'s notifications with the app's own alerts; [sound]
  /// and [vibrate] play them (the system's, unless a test records them).
  AppNotificationSink({
    required this.platform,
    required this.banner,
    Future<void> Function()? sound,
    Future<void> Function()? vibrate,
  }) : _sound = sound ?? _systemSound,
       _vibrate = vibrate ?? HapticFeedback.mediumImpact;

  /// What the platform draws.
  final NotificationSink platform;

  /// The in-app banner's behaviour.
  final InAppNoticeController banner;

  final Future<void> Function() _sound;
  final Future<void> Function() _vibrate;

  static Future<void> _systemSound() => SystemSound.play(SystemSoundType.alert);

  @override
  Future<void> post(ChatNotices chat, {required NoticeAlert alert}) =>
      platform.post(chat, alert: alert);

  @override
  Future<void> remove(CachedChatId chat) => platform.remove(chat);

  @override
  Future<void> removeAll() async {
    banner.dismiss();
    await platform.removeAll();
  }

  @override
  Future<void> summarize(NoticeSummary? summary) => platform.summarize(summary);

  @override
  Future<void> alert(NoticeAlert alert, {required CachedChatId chat}) async {
    switch (alert) {
      case NoticeAlert$Banner(:final notice, :final sound, :final vibrate):
        banner.show(notice);
        await _play(sound: sound, vibrate: vibrate);
      case NoticeAlert$InApp(:final sound, :final vibrate):
        await _play(sound: sound, vibrate: vibrate);
      case NoticeAlert$InChat():
        await _play(sound: true, vibrate: false);
      case NoticeAlert$None() || NoticeAlert$System():
        break;
    }
  }

  Future<void> _play({required bool sound, required bool vibrate}) =>
      Future.wait([if (sound) _sound(), if (vibrate) _vibrate()]);

  @override
  Future<void> setBadge(int count) => platform.setBadge(count);

  @override
  void Function() listen(void Function(NoticeResponse response) onResponse) =>
      platform.listen(onResponse);
}
