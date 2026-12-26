import 'package:chat_scroll_view_example/src/feature/audio/data/tone_catalog_device.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/account_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/chat_open_requests.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/message_tones.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notice_sound_pickers.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_prompt.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:flutter/foundation.dart' show immutable;

/// The app's notifications: the permission, the ask for it and the chats a
/// tap opens.
///
/// Message notices follow the account's sync, so an app has them
/// ([NotificationsGroup$Synced]) exactly where its account is synced.
@immutable
sealed class NotificationsGroup {
  const NotificationsGroup._({
    required this.access,
    required this.prompt,
    required this.opens,
  });

  /// See [NotificationsGroup$Synced].
  const factory NotificationsGroup.synced({
    required NotificationAccessPort? access,
    required NotificationPrompt? prompt,
    required ChatOpenRequests opens,
    required NotificationSettingsStore settings,
    required AccountNotifications messages,
    required ToneCatalog$Device tones,
    required NoticeSoundPickers soundPickers,
    required MessageTones messageTones,
  }) = NotificationsGroup$Synced;

  /// See [NotificationsGroup$Unsynced].
  const factory NotificationsGroup.unsynced({
    required NotificationAccessPort? access,
    required NotificationPrompt? prompt,
    required ChatOpenRequests opens,
  }) = NotificationsGroup$Unsynced;

  /// The notification permission as the platform asks for it: the settings'
  /// row and the web's suggestion row ask through it; null on a platform
  /// with none to ask.
  final NotificationAccessPort? access;

  /// The ask for the permission (the message notices', and on Android the
  /// transfer envelope's too), run when the chat list first shows
  /// (`NotificationPromptGate`); null where nothing is asked at the start (a
  /// desktop without a permission, the web, a test).
  final NotificationPrompt? prompt;

  /// Chats a tapped notification or banner opens; the app's router opens
  /// them as a row does (`ChatOpenRouter`).
  final ChatOpenRequests opens;
}

/// The notifications of a synced account's messages.
final class NotificationsGroup$Synced extends NotificationsGroup {
  /// The notices [messages] shows under [settings].
  const NotificationsGroup$Synced({
    required super.access,
    required super.prompt,
    required super.opens,
    required this.settings,
    required this.messages,
    required this.tones,
    required this.soundPickers,
    required this.messageTones,
  }) : super._();

  /// The settings: per kind of chat on the server, in-app and badge on the
  /// device.
  final NotificationSettingsStore settings;

  /// The board, the banner and the chat being read.
  final AccountNotifications messages;

  /// The tones the account's notices can sound with.
  final ToneCatalog$Device tones;

  /// Opens the choice of a chat's sound, or a kind of chats'.
  final NoticeSoundPickers soundPickers;

  /// Saves the sounds of messages as tones.
  final MessageTones messageTones;
}

/// The permission alone: no sync, so no message to notify of.
final class NotificationsGroup$Unsynced extends NotificationsGroup {
  /// The permission.
  const NotificationsGroup$Unsynced({
    required super.access,
    required super.prompt,
    required super.opens,
  }) : super._();
}
