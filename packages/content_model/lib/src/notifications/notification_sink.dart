import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/notifications/notice_alert.dart';
import 'package:content_model/src/notifications/notice_board.dart';
import 'package:content_model/src/notifications/notice_response.dart';

/// The seam a platform implements to draw message notifications: one
/// notification per chat, a summary over them where the platform groups,
/// the badge, and the user's taps and actions coming back.
///
/// The sink decides nothing: which chats show, what they show, whether
/// they alert and what the badge reads are the model's. It knows how one
/// OS draws a chat's notification, its actions and its badge.
///
/// Every call may be made again with the same arguments: a post replaces
/// the chat's notification in place, a remove of a chat not shown does
/// nothing. A sink that cannot draw (permission denied) completes without
/// throwing; a throw is reported by the model and otherwise ignored.
abstract interface class NotificationSink {
  /// Draws [chat]'s notices, replacing its notification, alerting as
  /// [alert] ([NoticeAlert.none], [NoticeAlert.system] or
  /// [NoticeAlert.inApp]).
  Future<void> post(ChatNotices chat, {required NoticeAlert alert});

  /// Takes [chat]'s notification away.
  Future<void> remove(CachedChatId chat);

  /// Takes every notification of the account away (sign-out).
  Future<void> removeAll();

  /// Draws the summary over the chats on show, or takes it away when
  /// [summary] is null. Called only on a platform that groups.
  Future<void> summarize(NoticeSummary? summary);

  /// Alerts with no notification of its own, for [chat]: the in-app banner
  /// ([NoticeAlert.banner]), the open chat's sound ([NoticeAlert.inChat]),
  /// or the in-app sound and vibration alone ([NoticeAlert.inApp], where
  /// the banner's preview is off).
  Future<void> alert(NoticeAlert alert, {required CachedChatId chat});

  /// Sets the app's badge to [count]; 0 clears it.
  Future<void> setBadge(int count);

  /// Calls [onResponse] with each tap, reply, mark-read and swipe, once
  /// each, including the one that launched the app; the returned function
  /// stops it.
  void Function() listen(void Function(NoticeResponse response) onResponse);
}
