import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';
import 'package:content_model/content_model.dart';
import 'package:l/l.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show TransferEnvelope;
import 'package:web/web.dart' as web;

/// The web hook: the browser's notifications for the tab.
PlatformNotifications $platformNotifications({
  required NoticeStrings strings,
  required NotificationPolicy policy,
  required KeyValueStore store,
  TransferEnvelope? envelope,
  NoticeToneUri? toneUri,
}) => PlatformNotifications$JS(strings: strings, policy: policy);

/// The message notifications of a browser tab, over the page's
/// `Notification`.
///
/// One notification per chat (its tag the chat: the newest replaces the
/// one before), shown only while the tab is hidden, closed after the
/// policy's `autoClose`; silent (the browser's sound is not the app's). A
/// click focuses the tab and opens the chat. The badge is the installed
/// app's (`navigator.setAppBadge`, where the browser has it).
///
/// The permission is asked only from a click (the chat list's suggestion
/// row): a browser ignores an ask no gesture started.
final class PlatformNotifications$JS
    implements PlatformNotifications, NotificationSink {
  /// The notifications worded by [strings] under [policy].
  PlatformNotifications$JS({required this.strings, required this.policy});

  /// The words.
  final NoticeStrings strings;

  /// The platform's rules (the title form, the auto-close).
  final NotificationPolicy policy;

  final Map<CachedChatId, web.Notification> _$shown = {};
  final Map<CachedChatId, Timer> _$closers = {};
  final List<void Function(NoticeResponse response)> _$listeners = [];

  static bool get _supported => globalContext.has('Notification');

  // --- PlatformNotifications --------------------------------------------------

  @override
  NotificationSink get sink => this;

  @override
  NotificationAccessPort? get access =>
      _supported ? const NotificationAccessPort$JS() : null;

  @override
  bool get asksAtStart => false;

  @override
  bool get explainsRefusals => false;

  @override
  Future<void> start() async {}

  @override
  Future<void> afterFirstFrame() async {}

  @override
  void dispose() {
    for (final closer in _$closers.values) {
      closer.cancel();
    }
    _$listeners.clear();
  }

  // --- NotificationSink ---------------------------------------------------------

  @override
  Future<void> post(ChatNotices chat, {required NoticeAlert alert}) async {
    // The tab in view shows the chat list's counters; the browser's
    // notification is for the tab the user left.
    if (!_supported || !web.document.hidden) return;
    if (web.Notification.permission != 'granted') return;
    final newest = chat.newest;
    final text = NoticeText.of(
      newest,
      strings: strings,
      form: policy.titleForm,
    );
    _close(chat.chat);
    try {
      final notification = web.Notification(
        text.title,
        web.NotificationOptions(
          body: text.body,
          tag: chat.chat.value,
          silent: true,
          icon: newest.chatAvatarUrl ?? newest.sender.avatarUrl ?? '',
        ),
      );
      notification.onclick = ((web.Event _) {
        web.window.focus();
        notification.close();
        _deliver(NoticeResponse.opened(chat.chat, messageId: newest.messageId));
      }).toJS;
      _$shown[chat.chat] = notification;
      if (policy.autoClose case final after?) {
        _$closers[chat.chat] = Timer(after, () => _close(chat.chat));
      }
    } on Object catch (error, stackTrace) {
      l.w('The browser did not show a notification: $error', stackTrace);
    }
  }

  @override
  Future<void> remove(CachedChatId chat) async => _close(chat);

  @override
  Future<void> removeAll() async {
    _$shown.keys.toList().forEach(_close);
  }

  @override
  Future<void> summarize(NoticeSummary? summary) async {}

  @override
  Future<void> alert(NoticeAlert alert, {required CachedChatId chat}) async {}

  @override
  Future<void> setBadge(int count) async {
    final navigator = web.window.navigator as JSObject;
    if (!navigator.has('setAppBadge')) return;
    try {
      await (count == 0
              ? web.window.navigator.clearAppBadge()
              : web.window.navigator.setAppBadge(count))
          .toDart;
    } on Object catch (error) {
      l.w('The app badge was not set: $error');
    }
  }

  @override
  void Function() listen(void Function(NoticeResponse response) onResponse) {
    _$listeners.add(onResponse);
    return () => _$listeners.remove(onResponse);
  }

  void _close(CachedChatId chat) {
    _$closers.remove(chat)?.cancel();
    _$shown.remove(chat)?.close();
  }

  void _deliver(NoticeResponse response) {
    for (final listener in List.of(_$listeners)) {
      listener(response);
    }
  }
}

/// The tab's permission: the browser's own, asked from a click.
final class NotificationAccessPort$JS implements NotificationAccessPort {
  /// The access the browser answers.
  const NotificationAccessPort$JS();

  @override
  Future<NotificationAccess> access() async =>
      PlatformNotifications$JS._supported
      ? _of(web.Notification.permission)
      : NotificationAccess.blocked;

  @override
  Future<NotificationAccess> request() async {
    if (!PlatformNotifications$JS._supported) return NotificationAccess.blocked;
    final answer = await web.Notification.requestPermission().toDart;
    return _of(answer.toDart);
  }

  @override
  Future<void> openSettings() async {}

  static NotificationAccess _of(String permission) => switch (permission) {
    'granted' => NotificationAccess.granted,
    'denied' => NotificationAccess.blocked,
    _ => NotificationAccess.askable,
  };
}
