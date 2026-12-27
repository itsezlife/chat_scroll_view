import 'package:chat_capabilities/chat_capabilities.dart'
    show ReactionCapabilities;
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
import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/backend/notify_settings_server.dart';
import 'package:chat_scroll_view_example/src/backend/opened_content_server.dart';
import 'package:chat_scroll_view_example/src/backend/push_devices.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/model/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:meta/meta.dart';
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
  /// apart from it being [reachable]; null where the two are one.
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

  /// Which reactions there are, who reacted to the account's messages, and
  /// what the user may do with reactions.
  AccountReactions get reactions;

  /// Which voices and round videos were opened.
  OpenedContentServer get openedContent;

  /// The account's notification settings per kind of chat.
  NotifySettingsServer get notifySettings;

  /// The device's push registration.
  AccountPush get push;

  /// What the transfer engine uploads through.
  UploadTransport get uploads;

  /// Whether the server is reached, as the app's connection status counts it:
  /// turning true is when what it was not reached about is asked again.
  ValueListenable<bool> get reachable;

  /// What the server says of each chat beside its messages.
  AccountChats get chats;

  /// Who and what a message written in one of the chats may name.
  MentionDirectory get mentions;

  /// The packs of stickers and custom emoji the server keeps.
  AccountLibrary get library;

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

/// The server's side of presence: the package's seam, and what the app tells
/// the same server beside it.
abstract interface class PresenceRemote implements PresenceSource {
  /// Tells the server who sees the user's last seen time.
  Future<void> setPrivacy(LastSeenPrivacy privacy);
}

/// A server's messages of a chat, for the device's copy of them: what a chat
/// history (`ChatHistory`) reads, whichever server is behind it.
///
/// It answers a message under the id it shows at. Where the device numbers the
/// rows of what was sent ([AccountMessages.numbering]), those messages are the
/// outbox's to place and are not among the ones answered here; every other
/// message is.
///
/// A call throws [ChatHistoryUnreachable] when the server cannot be reached
/// or could not answer now; anything else thrown is the server's refusal.
abstract interface class ChatHistoryRemote {
  /// The messages of [chat] from [fromId] to [toId], both included, and where
  /// the chat ends; an id the server has no message at is left out.
  ///
  /// [scan] says that the read serves a search or a media list walking the
  /// chat, not rows about to show.
  Future<ChatHistorySpan> span(
    CachedChatId chat, {
    required int fromId,
    required int toId,
    bool scan = false,
  });

  /// The message [row] keeps on the device, in whichever form this server's
  /// messages are kept there (the history's and the update log's may differ).
  /// Throws a [FormatException] for a row in none.
  IChatMessage rowOf(CachedMessage row);

  /// Where [chat] begins and ends: asked once, as it opens.
  Future<ChatHistoryEnds> ends(CachedChatId chat);

  /// Whether the server answers and takes a chat's [readMark] on its own;
  /// false for one that says it with the account's chat list alone.
  bool get keepsReadMarks;

  /// Up to which message the user has read [chat]; null for never, and always
  /// where the server does not answer it ([keepsReadMarks]).
  Future<int?> readMark(CachedChatId chat);

  /// What changed in a chat since a point, for a device whose log was too
  /// far behind to list it; null for a server that has no such call.
  MessageChangesSource? get changes;
}

/// Where a chat begins and ends on the server ([ChatHistoryRemote.ends]).
@immutable
final class ChatHistoryEnds {
  /// A chat that ends at [newestId] and begins at [oldestId].
  const ChatHistoryEnds({required this.newestId, this.oldestId});

  /// The newest message; null for an empty chat.
  final int? newestId;

  /// The oldest message; null for an empty chat, and where the server does not
  /// say: the chat is read back to it.
  final int? oldestId;
}

/// A range of a chat's history as the server answers it
/// ([ChatHistoryRemote.span]).
@immutable
final class ChatHistorySpan {
  /// [messages], in ascending id, of a chat that goes from [oldestId] to
  /// [newestId] (both null for an empty one).
  const ChatHistorySpan(
    this.messages, {
    required this.oldestId,
    required this.newestId,
    required this.hasOlder,
    required this.hasNewer,
  });

  /// The messages of the range.
  final List<IChatMessage> messages;

  /// The chat's oldest message.
  final int? oldestId;

  /// The chat's newest message.
  final int? newestId;

  /// Whether the chat has messages before the range.
  final bool hasOlder;

  /// Whether the chat has messages after the range.
  final bool hasNewer;
}

/// The server of a [ChatHistoryRemote] was not reached, or could not answer
/// now: asked again later, it may.
final class ChatHistoryUnreachable implements Exception {
  /// The failure, with the transport's [cause].
  const ChatHistoryUnreachable([this.cause]);

  /// What the transport reported.
  final Object? cause;

  @override
  String toString() => switch (cause) {
    final cause? => '$cause',
    null => 'The server was not reached',
  };
}

/// What sends the user's messages to the server, and who numbers the rows
/// they get.
abstract interface class AccountMessages {
  /// Sends a message.
  OutgoingMessageSender<OutgoingPayload> get sender;

  /// Sends a delete or a read mark.
  ChatActionSender get actions;

  /// Sends an edit.
  OutgoingEditSender<MessageEdit> get edits;

  /// Whether a sent row sits at the server's id or at one of the device's.
  OutboxNumbering get numbering;

  /// Whether the server takes a message's media, sent or brought by an edit;
  /// a message with media is denied where it does not.
  bool get takesMedia;

  /// Every media item of the user's messages the server names by what the
  /// device sent, for one that keeps no bytes of them: the device's files the
  /// messages are still read from. Empty for a server with copies of its own.
  ///
  /// Asked before files are deleted. Throws when the server does not answer or
  /// an item cannot be read: what the messages name is then not known.
  Future<List<OutgoingMediaItem>> mediaOnDevice();

  /// Opens [chatId], shown from [source], and follows what the server says
  /// in it beside its messages. Called once per chat, before anything is sent
  /// from it; null for a server whose chat needs no such thing.
  OpenChatFeed? openChat(ChatId chatId, ChatDataSource source);
}

/// What a server told of an open chat, for one that tells it apart from the
/// chat's rows: a subscription that lasts as long as the chat is open.
///
/// Every value here is what the device has been told so far, there at once and
/// asked of nobody: [deliveries] and [readPoint] move as the server pushes, and
/// the rest stands as the last push left it ([isDeleted], [mediaOf], [reacted],
/// [reactionsOf], [opened]). The two calls that tell the server something
/// ([sendStarted], [removeItem]) are requests.
abstract interface class OpenChatFeed {
  /// Every message stored in the chat from now on. Account sync brings the
  /// same messages where it runs, and nobody listens then.
  Stream<OutboxStoredMessage> get deliveries;

  /// The server id up to which a peer has read the chat, or null before any
  /// read.
  ValueListenable<int?> get readPoint;

  /// Whether the server keeps its message [serverId] deleted.
  bool isDeleted(int serverId);

  /// The outbox took a message with media: the chat's peers may be told that
  /// it is on its way. Nothing waits for it, and one that did not arrive is
  /// not told again.
  void sendStarted(ClientMessageId clientMessageId);

  /// The user's media items of the message [serverId] as the server keeps
  /// them; empty for a message with none, or not known.
  Map<MediaItemId, OutgoingMediaItem> mediaOf(int serverId);

  /// Takes [item] out of the stored message [serverId]; false when the server
  /// was not reached or refused, and the item is still there.
  Future<bool> removeItem(int serverId, MediaItemId item);

  /// The messages with reactions, by server id.
  Iterable<int> get reacted;

  /// The reactions of the message [serverId] now; null for none.
  MessageReactions? reactionsOf(int serverId);

  /// The messages whose voice or round video was opened, by server id.
  Map<int, DateTime?> get opened;
}

/// The server's side of reactions beside a message's own: its counts and the
/// user's choice come with the message and the update log, and a choice or a
/// read goes out with [AccountMessages.actions].
///
/// A call throws [ReactionsUnreachable] when the server cannot be reached;
/// anything else thrown is the server's refusal.
abstract interface class AccountReactions {
  /// The emoji a message may be answered with, in the server's order, the same
  /// for every chat; [AvailableReactions.none] for a server that names none.
  /// What a chat allows of them is its rules' to say.
  ///
  /// A request, asked again at each launch: no update of the log carries a
  /// change.
  Future<AvailableReactions> available();

  /// Who reacted to a message.
  ReactorsSource get reactors;

  /// Where a chat's unread reactions are.
  UnreadReactionsSource get unread;

  /// What the user may do with reactions in [chat] now; null for a server
  /// whose rights of a chat ([AccountChats.facts]) say it already,
  /// and for a chat of another source.
  Future<ReactionCapabilities>? rightsIn(ChatId chat);
}

/// The device's push registration with the server. Declared, not wired: no
/// build has a push service's configuration.
typedef AccountPush = ({PushRegistry registry, PushTokenSource tokens});

/// What the server says of a chat when it is asked: what is in no summary the
/// account's update log tells.
// ignore: one_member_abstracts
abstract interface class AccountChats {
  /// What the server says of [chat] beside its messages and its place in the
  /// list: how many members it has, its slow mode, the documents its messages
  /// name, and the user's rights in it where the server tells them here (one
  /// that tells them with the chat's summary may leave them out). A chat the
  /// server does not have is answered with what holds in every chat, and one
  /// the user is no longer in with [ChatRights.removed].
  ///
  /// Asked as a chat opens. Facts may change when account sync tells the
  /// chat's summary again.
  ///
  /// Throws [ChatsUnreachable] when the server cannot be reached; anything
  /// else thrown is the server's refusal.
  Future<ChatFacts> facts(ChatId chat);
}

/// The server of an [AccountChats] was not reached: asked again later, it may
/// answer.
final class ChatsUnreachable implements Exception {
  /// The failure, with the transport's [cause].
  const ChatsUnreachable([this.cause]);

  /// What the transport reported.
  final Object? cause;

  @override
  String toString() => switch (cause) {
    final cause? => '$cause',
    null => 'The server was not reached',
  };
}
