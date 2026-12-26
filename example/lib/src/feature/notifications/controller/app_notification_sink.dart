import 'package:chat_ui/chat_ui.dart' show ChatCues, InAppNoticeController;
import 'package:content_model/content_model.dart';

/// The app's notification sink: the platform's notifications ([platform])
/// draw the board, the badge and the user's answers; the in-app banner
/// ([banner]) is the app's.
///
/// What an alert of the app's own sounds and feels like is taken out of it
/// before it comes here (`ChatNoticeCueSink`). A notification the system draws
/// is heard as [plays] says:
///
/// | [plays] | Its sound |
/// | --- | --- |
/// | null | the system's, by the notification |
/// | given | the app's: a tone of the user's at its volume, which the system's notifications of a desktop have no place for |
final class AppNotificationSink implements NotificationSink {
  /// The [platform]'s notifications with the app's own [banner].
  AppNotificationSink({
    required this.platform,
    required this.banner,
    this.plays,
  });

  /// What the platform draws.
  final NotificationSink platform;

  /// The in-app banner's behaviour.
  final InAppNoticeController banner;

  /// What plays the sounds of the notifications the system draws, or null
  /// where the system does.
  final ChatCues? plays;

  @override
  Future<void> post(ChatNotices chat, {required NoticeAlert alert}) =>
      platform.post(chat, alert: _heard(alert));

  NoticeAlert _heard(NoticeAlert alert) {
    final plays = this.plays;
    if (plays == null || alert is! NoticeAlert$System || !alert.isAudible) {
      return alert;
    }
    plays.alert(
      NoticeAlert.inApp(sound: alert.sound, vibrate: false, preview: false),
    );
    return alert.withoutSound();
  }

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
      case NoticeAlert$Banner(:final notice):
        banner.show(notice);
      case NoticeAlert$InApp() ||
          NoticeAlert$InChat() ||
          NoticeAlert$None() ||
          NoticeAlert$System():
        break;
    }
  }

  @override
  Future<void> setBadge(int count) => platform.setBadge(count);

  @override
  void Function() listen(void Function(NoticeResponse response) onResponse) =>
      platform.listen(onResponse);
}
