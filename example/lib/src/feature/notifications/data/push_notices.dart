import 'dart:collection';

import 'package:content_model/content_model.dart';

/// The notices a device shows from pushes while its sync is not running:
/// each chat's messages the pushes brought, drawn straight through a sink.
///
/// | Push | Effect |
/// | --- | --- |
/// | a message m of chat C, not shown | m on C; C posted, alerting |
/// | a message already shown | nothing |
/// | C read up to x | C's notices ≤ x go; C posted quietly, or removed |
/// | messages of C deleted | they go; C posted quietly, or removed |
///
/// What a background handler keeps between pushes; the app, once it runs,
/// [clear]s it and the sync's board replaces the notices by key.
final class PushNotices {
  /// The notices drawn by [sink], [perChat] kept per chat.
  PushNotices({required NotificationSink sink, this.perChat = 10})
    : _sink = sink;

  final NotificationSink _sink;

  /// The most notices a chat keeps (the newest).
  final int perChat;

  final Map<CachedChatId, SplayTreeMap<int, MessageNotice>> _$chats = {};

  /// The chats shown, by chat.
  Map<CachedChatId, List<MessageNotice>> get shown => {
    for (final MapEntry(key: chat, value: notices) in _$chats.entries)
      chat: List.unmodifiable(notices.values),
  };

  /// Applies [wakeUp] to what shows.
  Future<void> apply(PushWakeUp wakeUp) async {
    switch (wakeUp) {
      case PushWakeUp$Message(:final notice):
        final notices = _$chats.putIfAbsent(notice.chat, SplayTreeMap.new);
        if (notices.containsKey(notice.messageId)) return;
        notices[notice.messageId] = notice;
        while (notices.length > perChat) {
          notices.remove(notices.firstKey());
        }
        await _draw(
          notice.chat,
          notice.silent ? const NoticeAlert.none() : const NoticeAlert.system(),
        );
      case PushWakeUp$Read(:final chat, :final maxId):
        _$chats[chat]?.removeWhere((id, _) => id <= maxId);
        await _draw(chat, const NoticeAlert.none());
      case PushWakeUp$Deleted(:final chat, :final ids):
        if (_$chats[chat] case final notices?) ids.forEach(notices.remove);
        await _draw(chat, const NoticeAlert.none());
    }
  }

  /// Forgets every notice without touching what shows (the sync's board
  /// replaces them by key).
  void clear() => _$chats.clear();

  Future<void> _draw(CachedChatId chat, NoticeAlert alert) async {
    final notices = _$chats[chat];
    if (notices == null || notices.isEmpty) {
      _$chats.remove(chat);
      await _sink.remove(chat);
      return;
    }
    final newest = notices.values.last;
    await _sink.post(
      ChatNotices(
        chat: chat,
        title: newest.chatTitle,
        kind: newest.chatKind,
        notices: notices.values.toList(),
      ),
      alert: alert,
    );
  }
}
