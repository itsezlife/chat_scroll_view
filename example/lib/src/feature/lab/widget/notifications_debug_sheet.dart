import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/account_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/push_notices.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeTypography, ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';

/// The demo's notification drives for one chat, all without a backend:
///
/// - a peer posts in 5 s (time to leave the app or open another chat);
/// - the chat is read, or its newest incoming message deleted, "on another
///   device" (the demo server moves the account's log: the notice goes);
/// - the chat is muted or unmuted elsewhere;
/// - a peer mentions the user in 5 s, the chat muted first (it notifies);
/// - a push is simulated: a notice sealed with a key made here, opened by
///   the same codec and shown from the payload as a stopped app does,
///   while the running app hears its cursor;
/// - the board as the model holds it: each chat and its notices.
///
/// The timers run on after the sheet closes.
class NotificationsDebugSheet extends StatelessWidget {
  /// The drives of [chatId] over [log] and [server].
  const NotificationsDebugSheet({
    required this.notifications,
    required this.log,
    required this.server,
    required this.chatId,
    super.key,
  });

  /// The account's notifications.
  final AccountNotifications notifications;

  /// The demo server's account log.
  final SyncSource$Fake log;

  /// The demo server.
  final ChatServer$Fake server;

  /// The open chat.
  final ChatId chatId;

  /// How long a drive waits before its peer posts.
  static const Duration delay = Duration(seconds: 5);

  /// Key of the drive [id] (`post`, `read`, `delete`, `mute`, `mention`,
  /// `push`).
  static ValueKey<String> driveKey(String id) =>
      ValueKey('notifications-drive-$id');

  /// Shows the sheet over [context]'s navigator ([AppSheet]).
  static Future<void> show(
    BuildContext context, {
    required AccountNotifications notifications,
    required SyncSource$Fake log,
    required ChatServer$Fake server,
    required ChatId chatId,
  }) => AppSheet.show<void>(
    context,
    builder: (_) => NotificationsDebugSheet(
      notifications: notifications,
      log: log,
      server: server,
      chatId: chatId,
    ),
  );

  // The newest message a peer posted to the chat on the server, if any.
  ChatServerMessage? _newestIncoming() {
    if (!server.isOpen(chatId)) return null;
    final incoming = server
        .history(chatId)
        .where((message) => message.senderId != log.self.id);
    return incoming.isEmpty ? null : incoming.last;
  }

  void _postLater({required String body, bool mention = false}) =>
      Timer(delay, () => log.postPeer(chatId, body: body, mention: mention));

  void _readElsewhere() {
    if (_newestIncoming() case final message?) {
      server.markReadByUser(chatId, message.id);
    }
  }

  void _deleteElsewhere() {
    if (_newestIncoming() case final message?) {
      server.deleteMessages(chatId, [message.id]);
    }
  }

  void _toggleMute() => log.setMuted(chatId, muted: !log.isMuted(chatId));

  void _mentionInMuted() {
    if (!log.isMuted(chatId)) log.setMuted(chatId, muted: true);
    _postLater(body: '@you, a look at this?', mention: true);
  }

  // A push as the server seals it, opened by the same codec: a stopped app
  // shows it from the payload; the running one only hears the cursor.
  Future<void> _simulatePush() async {
    final key = NoticePayloadCodec.newKey();
    final codec = NoticePayloadCodec(
      key: key,
      keyId: NoticePayloadCodec.keyIdOf(key),
    );
    final chat = chatId;
    final summary = notifications.notifications.board.value.of(chat);
    final notice = MessageNotice(
      chat: chat,
      // Past any message the chat has: the push's own.
      messageId: 1 << 30,
      sender: const NoticeSender(name: 'Push'),
      chatTitle: summary?.title ?? chatId,
      chatKind: summary?.kind ?? ChatKind.direct,
      preview: MessagePreview.text(
        'Sealed for this device, opened from the payload',
      ),
      date: DateTime.now(),
      origin: NoticeOrigin.push,
    );
    final wire = codec.encode(PushWakeUp.message(notice, pts: log.pts));
    final opened = codec.decode(Map<String, Object?>.of(wire));
    await PushNotices(sink: notifications.platform.sink).apply(opened);
    notifications.notifications.pushed(opened);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = ChromeTypography.of(context).copyWith(color: colors.onSurface);
    final small = text.copyWith(fontSize: 12);
    final heading = text.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: colors.primary,
    );
    Widget button(String id, String label, VoidCallback onPressed) =>
        OutlinedButton(
          key: driveKey(id),
          onPressed: onPressed,
          child: Text(label, style: text),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Notifications', style: heading),
          const SizedBox(height: 4),
          Text(
            'A drive with a wait gives time to leave the app or open '
            'another chat.',
            style: small,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              button(
                'post',
                'Peer writes in 5 s',
                () => _postLater(body: 'Written while you looked away'),
              ),
              button('read', 'Read on another device', _readElsewhere),
              button('delete', 'Deleted on another device', _deleteElsewhere),
              button(
                'mute',
                log.isMuted(chatId) ? 'Unmute elsewhere' : 'Mute elsewhere',
                _toggleMute,
              ),
              button('mention', 'Mention in muted in 5 s', _mentionInMuted),
              button(
                'push',
                'Simulate a push',
                () => unawaited(_simulatePush()),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('The board', style: heading),
          const SizedBox(height: 4),
          ValueListenableBuilder<NoticeBoard>(
            valueListenable: ValueListenableBridge(
              notifications.notifications.board,
            ),
            builder: (context, board, _) => Text(
              board.isEmpty
                  ? 'Nothing on show.'
                  : [
                      for (final chat in board.chats)
                        '${chat.title}: ${chat.notices.length} on show, '
                            '${chat.unreadCount} unread',
                    ].join('\n'),
              style: small,
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
