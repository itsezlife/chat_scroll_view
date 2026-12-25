import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatListLocalChange;
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_entry.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/account_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/chat_open_requests.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notice_replies.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_prompt.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notify_settings_server.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:content_model/content_model.dart';

/// What [NotificationsComposition.show] makes: the permission and the ask for
/// it, and, with account sync, the settings and the account's notifications.
typedef NotificationParts = ({
  NotificationAccessPort? access,
  NotificationPrompt? prompt,
  NotificationSettingsStore? settings,
  AccountNotifications? notifications,
});

/// The message notifications beside the account's sync: the platform's sink,
/// the settings, the notice board and what an answer on a notice does.
abstract final class NotificationsComposition {
  /// The notifications of [sync]'s commits on [platform]; without account
  /// sync only the permission.
  ///
  /// The platform's plugin, its channels and the settings read from [server]
  /// are started, not awaited; the tap that launched the app and the answers
  /// given while it was not running are read after the first frame. Only the
  /// settings store's read is awaited: it decides what the first commits
  /// notify, and it is one key-value read. A tapped notice opens its chat
  /// through [opens]; a reply and a read go through [outbox], a reply to a
  /// chat not opened yet once [chats] opened it. [isSaved] names the user's
  /// own saved chat.
  static Future<NotificationParts> show({
    required TeardownStack teardowns,
    required StartWork start,
    required PlatformNotifications platform,
    required NotificationPolicy policy,
    required KeyValueStore storage,
    required NotifySettingsServer server,
    required AccountSync? sync,
    required AppOutbox outbox,
    required ChatOpenRequests opens,
    required ChatRepository chats,
    required bool Function(ChatId chat) isSaved,
  }) async {
    final prompt = switch (platform.access) {
      final access? when platform.asksAtStart => NotificationPrompt(
        access: access,
        store: storage,
        explainsRefusals: platform.explainsRefusals,
      ),
      _ => null,
    };
    unawaited(start('the notifications plugin', platform.start));
    unawaited(
      start(
        'the notification launch',
        afterFirstFrame: true,
        platform.afterFirstFrame,
      ),
    );
    if (sync == null) {
      teardowns.add(platform.dispose);
      return (
        access: platform.access,
        prompt: prompt,
        settings: null,
        notifications: null,
      );
    }
    final settings = teardowns.own<NotificationSettingsStore>(
      await NotificationSettingsStore.load(storage, defaults: policy.defaults),
      (settings) => settings.dispose(),
    )..connect(server);
    final replies = NoticeReplies(
      chats: chats,
      outbox: outbox,
      kindOf: (chat) => switch (sync.chatList.value
          .where((summary) => summary.chat == chat)
          .firstOrNull) {
        final summary? => ChatListEntry.ofSummary(
          summary,
          saved: isSaved(ChatId.ofAccount(chat)),
        ).kind,
        null => ChatDeliveryKind.standard,
      },
    );
    final notifications = teardowns.own<AccountNotifications>(
      AccountNotifications(
        platform: platform,
        policy: policy,
        settings: settings,
        engine: sync.engine,
        chats: () => sync.chatList.value,
        opens: opens,
        reply: (chat, text) => unawaited(replies.send(chat, text)),
        // The list shows the read at once (its counter drops before the
        // server answers), as a read in the open chat does.
        read: (chat, upTo) {
          outbox.chat(ChatId.ofAccount(chat)).markRead(upTo);
          sync.localChanges.put(chat, ChatListLocalChange.readUpTo(upTo));
        },
      ),
      (notifications) => notifications.dispose(),
    )..start();
    return (
      access: platform.access,
      prompt: prompt,
      settings: settings,
      notifications: notifications,
    );
  }
}
