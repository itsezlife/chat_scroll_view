import 'package:chat_outbox/chat_outbox.dart'
    show
        ChatActionSender,
        ClientMessageId,
        OutboxNumbering,
        OutboxStoredMessage,
        OutgoingEditSender,
        OutgoingMessageSender;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatDataSource, IChatMessage;
import 'package:chat_scroll_view_example/src/backend/account_commands.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notify_settings_server.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/push_devices.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outgoing_payload.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:mpx_transfer/mpx_transfer.dart' show UploadTransport;

/// The server the account is on, as the seams it answers: one object the
/// initialization builds from the configuration's choice, and the only thing
/// the rest of the app knows of that choice.
///
/// A feature is handed the member it needs, never the whole bundle where a
/// member will do, and never asks which server is behind it: what one server
/// does not do is that member's answer (a refusal, a null where the member
/// says so).
abstract interface class AccountBackend {
  /// The signed-in user.
  AccountSession get session;

  /// The account's update log.
  SyncSource get sync;

  /// Whether the update log's live feed is up, for a server whose feed drops
  /// apart from its [link]; null where the two are one.
  ValueListenable<bool>? get feed;

  /// Who types and who is online, and what the server tells others of the
  /// user.
  PresenceRemote get presence;

  /// The chats' messages as the server keeps them.
  ChatHistoryRemote get history;

  /// What sends the user's messages, edits and deletes.
  AccountMessages get messages;

  /// The user's changes to the account.
  AccountCommands get commands;

  /// The account's notification settings per kind of chat.
  NotifySettingsServer get notifySettings;

  /// The device's push registration.
  AccountPush get push;

  /// What the transfer engine uploads through.
  UploadTransport get uploads;

  /// Whether the server can be reached, on the app's connection status.
  TransportLink get link;

  /// What an open chat reads its messages from.
  AccountChats get chats;

  /// Lets go of the server. Idempotent.
  void dispose();
}

/// The user an [AccountBackend] acts as.
abstract interface class AccountSession {
  /// Which account cache this server fills: the cache of another one is
  /// dropped before this one's log is followed.
  String get account;

  /// The user, once known this run (signed in, or read from the device);
  /// null before. A message is theirs when it is from this user's id.
  SelfUser? get user;

  /// The user this device signed in as before, read from the device alone;
  /// null before the first sign-in, and for a server whose user is fixed.
  Future<SelfUser?> storedUser();

  /// The user, signed in when they are not yet. Throws when the server
  /// cannot be reached or will not sign the device in.
  Future<SelfUser> signIn();
}

/// The server's side of presence: the package's seam, and the two things
/// the app asks of the same server beside it.
abstract interface class PresenceRemote implements PresenceSource {
  /// Tells the server who sees the user's last seen time.
  Future<void> setPrivacy(LastSeenPrivacy privacy);

  /// The user [message] of [chat], as the account's log brought it, came
  /// from; null for nobody known.
  UserId? userOf(CachedChatId chat, CachedMessage message);
}

/// A server's messages of a chat, for the device's copy of them.
///
/// Ticket 10 puts one chat history over it for both servers; until then the
/// open chats read [AccountChats] and only [changes] is used.
abstract interface class ChatHistoryRemote {
  /// The messages of [chat] from [fromId] to [toId], both included, in
  /// ascending id; an id the server has no message at is left out.
  Future<List<IChatMessage>> span(
    CachedChatId chat, {
    required int fromId,
    required int toId,
  });

  /// The id of [chat]'s newest message; null for an empty chat.
  Future<int?> newestId(CachedChatId chat);

  /// What changed in a chat since a point, for a device whose log was too
  /// far behind to list it; null for a server that has no such call.
  MessageChangesSource? get changes;
}

/// What sends the user's messages to the server, and who numbers the rows
/// they get.
abstract interface class AccountMessages {
  /// Sends a message.
  OutgoingMessageSender<DemoOutgoingPayload> get sender;

  /// Sends a delete or a read mark.
  ChatActionSender get actions;

  /// Sends an edit.
  OutgoingEditSender<DemoMessageEdit> get edits;

  /// Whether a sent row sits at the server's id or at one of the device's.
  OutboxNumbering get numbering;

  /// Opens [chatId], shown from [source], and answers what the server says
  /// in it beside its messages. Called once per chat, before anything is sent
  /// from it; null for a server whose chat needs no such thing.
  OpenChatRemote? openChat(ChatId chatId, ChatDataSource source);
}

/// What a server tells of an open chat without account sync, and takes of it
/// beside the outbox's own messages.
abstract interface class OpenChatRemote {
  /// Every message stored in the chat from now on. Account sync brings the
  /// same messages where it runs, and nobody listens then.
  Stream<OutboxStoredMessage> get deliveries;

  /// The server id up to which a peer has read the chat, or null before any
  /// read.
  ValueListenable<int?> get readPoint;

  /// Whether the server keeps its message [serverId] deleted.
  bool isDeleted(int serverId);

  /// The outbox took a message with media: the chat's peers may be told that
  /// it is on its way.
  void sendStarted(ClientMessageId clientMessageId);

  /// Takes [item] out of the stored message [serverId].
  void removeItem(int serverId, MediaItemId item);
}

/// The device's push registration with the server. Declared, not wired: no
/// build has a push service's configuration.
typedef AccountPush = ({PushRegistry registry, PushTokenSource tokens});

/// Where an open chat reads its messages from today: a whole data source per
/// chat, each server its own kind.
///
/// Ticket 12 replaces it with one chat history over [ChatHistoryRemote].
abstract interface class AccountChats {
  /// The chat the app opens where none is named.
  ChatId get start;

  /// Whether a chat's id names the same conversation at the next launch, so
  /// that its reading position and unsent text are worth keeping.
  bool get outliveLaunch;

  /// The chats the app ships with, archived ones included, known before the
  /// update log is read; empty for a server whose chats are all its own. The
  /// user's drafts of these are the account's; other chats keep theirs on
  /// the device alone so far.
  List<ChatSummary> get bundled;

  /// Whether [chat] is the user's own saved chat.
  bool isSaved(CachedChatId chat);

  /// Makes the source of [chatId]; null where the chat screen's own is the
  /// chat's. [sync] keeps it current and [catchUp] brings it up to date
  /// after the log could not.
  Future<ChatDataSource> Function()? loaderOf(
    ChatId chatId, {
    SyncEngine? sync,
    MessageCatchUp? catchUp,
  });
}
