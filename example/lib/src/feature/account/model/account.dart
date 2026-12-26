import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_facts.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_connection.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_presence.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:flutter/foundation.dart' show immutable;

/// The signed-in account: the server it is on, what goes out to it and the
/// chats it has.
///
/// Every app has one. Whether account sync keeps it current is its type:
/// what needs the chat list or the update log takes an [Account$Synced], and
/// so cannot run without one.
@immutable
sealed class Account {
  const Account._({
    required this.backend,
    required this.connection,
    required this.outbox,
    required this.chats,
    required this.chatFacts,
    required this.chatRights,
    required this.lastSeen,
  });

  /// See [Account$Synced].
  const factory Account.synced({
    required AccountBackend backend,
    required AccountConnection connection,
    required AppOutbox outbox,
    required ChatRepository chats,
    required AccountChatFacts chatFacts,
    required AccountChatRights chatRights,
    required StoredSetting<LastSeenPrivacy> lastSeen,
    required AccountSync sync,
    required AccountPresence? presence,
  }) = Account$Synced;

  /// See [Account$Unsynced].
  const factory Account.unsynced({
    required AccountBackend backend,
    required AccountConnection connection,
    required AppOutbox outbox,
    required ChatRepository chats,
    required AccountChatFacts chatFacts,
    required AccountChatRights chatRights,
    required StoredSetting<LastSeenPrivacy> lastSeen,
  }) = Account$Unsynced;

  /// The server the account is on, by the seams it answers.
  final AccountBackend backend;

  /// The app's connection status (waiting for network, connecting,
  /// updating, online) and what the headers show of it.
  final AccountConnection connection;

  /// The outgoing messages of every chat: the outbox and each chat's
  /// binding ([AppOutbox.chat]).
  final AppOutbox outbox;

  /// The account's chats, each opened over its history on [backend]: for a
  /// screen, and for a send with none.
  final ChatRepository chats;

  /// What the server says of each chat when asked (the member count, the slow
  /// mode, the documents), the device's copy first.
  final AccountChatFacts chatFacts;

  /// What the user may do in each chat, however the server tells it.
  final AccountChatRights chatRights;

  /// Who sees the user's last seen time and online status.
  final StoredSetting<LastSeenPrivacy> lastSeen;
}

/// An account kept current by account sync.
final class Account$Synced extends Account {
  /// The account [sync] follows.
  const Account$Synced({
    required super.backend,
    required super.connection,
    required super.outbox,
    required super.chats,
    required super.chatFacts,
    required super.chatRights,
    required super.lastSeen,
    required this.sync,
    required this.presence,
  }) : super._();

  /// The chat list, the engine every chat follows and the outbox's receipts.
  final AccountSync sync;

  /// Who types, who is online and the device's own status; null in a run
  /// that leaves presence out (`InitializationEnvironment.presence`).
  final AccountPresence? presence;
}

/// An account nothing keeps current: no chat list, no update log. Its chats
/// open and send all the same.
final class Account$Unsynced extends Account {
  /// The account alone.
  const Account$Unsynced({
    required super.backend,
    required super.connection,
    required super.outbox,
    required super.chats,
    required super.chatFacts,
    required super.chatRights,
    required super.lastSeen,
  }) : super._();
}
