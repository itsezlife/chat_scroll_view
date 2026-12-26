import 'package:chat_capabilities/chat_capabilities.dart' show ChatCapabilities;
import 'package:chat_outbox/chat_outbox.dart' show OutgoingStatus;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatListLocalChanges;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_action_log.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_entry.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_stores.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_ui/chat_ui.dart' show ChatListPresence;
import 'package:chrome_foundation/chrome_foundation.dart' show PeekController;
import 'package:content_model/content_model.dart'
    show CachedChatId, ChatList, ChatTopMessage, ConnectionStatus;
import 'package:flutter/foundation.dart';

/// What the chat list reads and writes, handed to its screen as one value:
/// the account's list and the ways to change it, what the outbox holds
/// unsent, and the choices kept on the device.
///
/// The host owns every part; the main list and the archive's page share
/// the same ones.
@immutable
final class ChatListDependencies {
  /// The chat list's parts.
  const ChatListDependencies({
    required this.chatList,
    required this.localChanges,
    required this.actionLog,
    required this.accountCommands,
    required this.unsent,
    required this.isSaved,
    required this.capabilitiesOf,
    required this.stores,
    required this.peeks,
    required this.connection,
    this.playback,
    this.presence,
    this.notificationSuggestion,
  });

  /// The chats as account sync keeps them.
  final ChatList chatList;

  /// The user's changes to [chatList] the server has not confirmed, shared
  /// with the chats the list opens (each puts the reads it makes).
  final ChatListLocalChanges localChanges;

  /// Where the commands on whole chats go: the outbox's action log.
  final ChatListActionLog actionLog;

  /// Where the user's chat filters (folder tabs) and contacts are written.
  final AccountCommands accountCommands;

  /// What the outbox holds of each chat.
  final ChatListUnsent unsent;

  /// Whether a chat is the user's own saved one.
  final bool Function(CachedChatId chat) isSaved;

  /// What the user may do now in the chat an entry opens: whether its row
  /// takes files dragged over it.
  final ChatCapabilities Function(ChatListEntry entry) capabilitiesOf;

  /// The choices kept on the device.
  final ChatListStores stores;

  /// The app's peeks: one at a time, the one blur setting.
  final PeekController peeks;

  /// The connection status the title gives way to while the app is not
  /// online.
  final ValueListenable<ConnectionStatus> connection;

  /// Who types in each chat and whether a direct chat's user is online;
  /// null shows neither.
  final ChatListPresence? presence;

  /// The notification permission a suggestion row at the list's foot asks
  /// for from a click (the web); null shows no row.
  final NotificationAccessPort? notificationSuggestion;

  /// What plays, whose bar is under the header; null shows none.
  final AppPlayback? playback;
}

/// The messages of each chat still on their way or failed, as the outbox
/// tells the chat list of them.
@immutable
final class ChatListUnsent {
  /// What an outbox answers.
  const ChatListUnsent({
    required this.statusOf,
    required this.tops,
    required this.wasSent,
    required this.changes,
  });

  /// The status of a chat's unsent message, for the mark
  /// of its top message; null for none.
  final OutgoingStatus? Function(ChatId chat) statusOf;

  /// The newest unsent message of each chat, shown as its top
  /// message until the server has it.
  final Map<ChatId, ChatTopMessage> Function() tops;

  /// Whether the last message of a chat that stopped being unsent was sent
  /// (false: cancelled).
  final bool Function(ChatId chat) wasSent;

  /// Notifies when [statusOf] or [tops] may answer otherwise.
  final Listenable changes;
}
