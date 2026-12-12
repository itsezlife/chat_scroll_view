import 'package:content_model/content_model.dart';

/// One call a [FakeNotificationSink] heard, in order.
typedef NotificationSinkCall = ({String call, Object? argument});

/// An in-memory [NotificationSink] for tests: a platform that draws
/// nothing and remembers everything.
///
/// [shown] is what the platform would show now, by chat; [summary] and
/// [badge] likewise. [posts], [removals], [alerts] and [calls] record every
/// call in order. [respond] plays the user acting on a notification. Every
/// call fails with [failure] when set.
final class FakeNotificationSink implements NotificationSink {
  /// The notifications on show, by chat.
  final Map<CachedChatId, ChatNotices> shown = {};

  /// The summary on show, or null.
  NoticeSummary? summary;

  /// The badge, or null before one was set.
  int? badge;

  /// Every post, in order.
  final List<({ChatNotices chat, NoticeAlert alert})> posts = [];

  /// Every remove, in order (one per chat; [removeAll] adds none).
  final List<CachedChatId> removals = [];

  /// Every alert without a notification, in order.
  final List<({NoticeAlert alert, CachedChatId chat})> alerts = [];

  /// Every call, in order, by name.
  final List<NotificationSinkCall> calls = [];

  /// When non-null, every call fails with it.
  Exception? failure;

  final List<void Function(NoticeResponse)> _$listeners = [];

  /// How many listeners are attached.
  int get listenerCount => _$listeners.length;

  /// Plays [response] on every listener.
  void respond(NoticeResponse response) {
    for (final listener in List.of(_$listeners)) {
      listener(response);
    }
  }

  /// Forgets the recorded calls; [shown], [summary] and [badge] stay.
  void clearLog() {
    posts.clear();
    removals.clear();
    alerts.clear();
    calls.clear();
  }

  Future<void> _record(String call, Object? argument) async {
    calls.add((call: call, argument: argument));
    if (failure case final failure?) throw failure;
  }

  @override
  Future<void> post(ChatNotices chat, {required NoticeAlert alert}) {
    posts.add((chat: chat, alert: alert));
    shown[chat.chat] = chat;
    return _record('post', chat.chat);
  }

  @override
  Future<void> remove(CachedChatId chat) {
    removals.add(chat);
    shown.remove(chat);
    return _record('remove', chat);
  }

  @override
  Future<void> removeAll() {
    shown.clear();
    summary = null;
    return _record('removeAll', null);
  }

  @override
  Future<void> summarize(NoticeSummary? summary) {
    this.summary = summary;
    return _record('summarize', summary);
  }

  @override
  Future<void> alert(NoticeAlert alert, {required CachedChatId chat}) {
    alerts.add((alert: alert, chat: chat));
    return _record('alert', chat);
  }

  @override
  Future<void> setBadge(int count) {
    badge = count;
    return _record('setBadge', count);
  }

  @override
  void Function() listen(void Function(NoticeResponse response) onResponse) {
    _$listeners.add(onResponse);
    var stopped = false;
    return () {
      if (stopped) return;
      stopped = true;
      _$listeners.remove(onResponse);
    };
  }
}
