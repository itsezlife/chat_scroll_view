import 'package:chat_ui/chat_ui.dart' show InAppNoticeController;
import 'package:content_model/content_model.dart';

/// The app's notification sink: the platform's notifications ([platform])
/// draw the board, the badge and the user's answers; the in-app banner
/// ([banner]) is the app's.
///
/// It plays nothing. What an alert sounds and feels like is taken out of it
/// before it comes here (`ChatNoticeCueSink`).
final class AppNotificationSink implements NotificationSink {
  /// The [platform]'s notifications with the app's own [banner].
  AppNotificationSink({required this.platform, required this.banner});

  /// What the platform draws.
  final NotificationSink platform;

  /// The in-app banner's behaviour.
  final InAppNoticeController banner;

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
