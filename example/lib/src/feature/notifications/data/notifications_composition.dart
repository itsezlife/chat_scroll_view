import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatListLocalChange;
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/tone_catalog_device.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_entry.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/account_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/chat_open_requests.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/message_tones.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notice_replies.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notice_sound_pickers.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_prompt.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_ui/chat_ui.dart' show ChatCues;
import 'package:content_model/content_model.dart';

/// The message notifications beside the account's sync: the platform's sink,
/// the settings, the notice board and what an answer on a notice does.
abstract final class NotificationsComposition {
  /// The notifications of [account]'s commits on [platform]; of one without
  /// sync, only the permission.
  ///
  /// The platform's plugin, its channels and the settings read from [server]
  /// are started, not awaited; the tap that launched the app and the answers
  /// given while it was not running are read after the first frame. Only the
  /// settings store's read is awaited: it decides what the first commits
  /// notify, and it is one key-value read. A reply and a read go through the
  /// account's outbox, a reply to a chat not opened yet once it is. A notice
  /// inside the app sounds through what [cuesOf] makes of the tones [tonesOf]
  /// gives the account; with [playsPosted] a notification the system draws
  /// does too. It is quiet by [activity] and [quietModes]. The user chooses
  /// the sounds through what [soundPickersOf] makes, and saves a message's
  /// as one with what [messageTonesOf] does.
  static Future<NotificationsGroup> show({
    required TeardownStack teardowns,
    required StartWork start,
    required PlatformNotifications platform,
    required NotificationPolicy policy,
    required KeyValueStore storage,
    required Account account,
    required ToneCatalog$Device Function(AccountCacheOwner account) tonesOf,
    required ChatCues Function(ToneCatalog tones) cuesOf,
    required NoticeSoundPickers Function(
      NotificationSettingsStore settings,
      ToneCatalog tones,
    )
    soundPickersOf,
    required MessageTones Function(ToneCatalog tones) messageTonesOf,
    required bool playsPosted,
    required NoticeActivity Function() activity,
    QuietModes? quietModes,
  }) async {
    final opens = ChatOpenRequests();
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
    final AccountSync sync;
    switch (account) {
      case Account$Synced():
        sync = account.sync;
      case Account$Unsynced():
        teardowns.add(platform.dispose);
        return NotificationsGroup.unsynced(
          access: platform.access,
          prompt: prompt,
          opens: opens,
        );
    }
    final Account(:backend, :outbox) = account;
    final owner = AccountCacheOwner(
      backend.session.account,
      user: backend.session.user?.id.value,
    );
    final tones = tonesOf(owner);
    final settings = teardowns.own<NotificationSettingsStore>(
      await NotificationSettingsStore.load(
        storage,
        account: owner,
        defaults: policy.defaults,
      ),
      (settings) => settings.dispose(),
    )..connect(backend.notifySettings, reachable: backend.reachable);
    final replies = NoticeReplies(
      chats: account.chats,
      outbox: outbox,
      kindOf: (chat) => switch (sync.chatList.value
          .where((summary) => summary.chat == chat)
          .firstOrNull) {
        final summary? => ChatListEntry.ofSummary(summary).kind,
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
        cues: cuesOf(tones),
        playsPosted: playsPosted,
        activity: activity,
        quietModes: quietModes,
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
    return NotificationsGroup.synced(
      access: platform.access,
      prompt: prompt,
      opens: opens,
      settings: settings,
      messages: notifications,
      tones: tones,
      soundPickers: soundPickersOf(settings, tones),
      messageTones: messageTonesOf(tones),
    );
  }
}
