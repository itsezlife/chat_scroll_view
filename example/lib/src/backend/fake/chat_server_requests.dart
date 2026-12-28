import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_history.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_library.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_people.dart';

/// What the app asks the in-process server, by the handler that answers it.
enum ChatServerRequest {
  /// `SyncSource.state`.
  syncState,

  /// `SyncSource.difference`.
  difference,

  /// `SyncSource.chats`.
  chatList,

  /// `SyncSource.chatsById`.
  chatsById,

  /// `SyncSource.filters`.
  filters,

  /// [ChatServerHistory.ends].
  historyEnds,

  /// [ChatServerHistory.span].
  history,

  /// `MessageChangesSource.changesSince`.
  messageChanges,

  /// `AccountMessages.mediaOnDevice`.
  mediaOnDevice,

  /// [ChatServer$Fake.send].
  send,

  /// The user's edit of a message.
  edit,

  /// The user's delete of a message.
  deleteMessage,

  /// The user's removal of one item of a message.
  removeItem,

  /// The word that a message with media is on its way.
  sendStarted,

  /// The user's read mark.
  readMark,

  /// The user's reactions on a message.
  react,

  /// The user's reading of the reactions on their messages.
  readReactions,

  /// [ChatServer$Fake.openContent].
  openContent,

  /// A command of the chat list (a pin, a mute, a deleted chat).
  chatCommand,

  /// A change of the chat filters.
  filterCommand,

  /// A change of the contacts.
  contactCommand,

  /// `PresenceSource.statuses`.
  statuses,

  /// `PresenceSource.chatOnline`.
  chatOnline,

  /// `PresenceSource.setOnline`.
  setOnline,

  /// `PresenceSource.sendAction`.
  sendAction,

  /// `PresenceRemote.setPrivacy`.
  lastSeenPrivacy,

  /// `ReactorsSource.page`.
  reactors,

  /// `UnreadReactionsSource.oldest`.
  unreadReaction,

  /// `NotifySettingsServer.get`.
  notifySettings,

  /// `NotifySettingsServer.set` and `reset`.
  changeNotifySettings,

  /// [ChatServerPeople.members].
  members,

  /// [ChatServerPeople.hashtags].
  hashtags,

  /// [ChatServerPeople.mentionable].
  mentionable,

  /// [ChatServer$Fake.chatFacts].
  chatFacts,

  /// [ChatServer$Fake.availableReactions].
  availableReactions,

  /// [ChatServerLibrary.installed].
  installedPacks,

  /// [ChatServerLibrary.pack].
  pack,

  /// [ChatServerLibrary.contents].
  packContents,

  /// [ChatServerLibrary.search].
  searchContent,

  /// [ChatServerLibrary.describe].
  describeContent,

  /// [ChatServerLibrary.file].
  file,

  /// A call of `UploadTransport`: a file's upload opened, a part of it, its
  /// end.
  upload,
}

/// The one way of the app's requests to the in-process server: every one is
/// answered through [answer], so each can be slow, cut off or refused as a real
/// server's.
///
/// | | Every request | One kind of request |
/// | --- | --- | --- |
/// | slow | [latency] | [latencies] |
/// | not reached | [isCut]: the network gone, the server silent or closed | |
/// | refused | | [refusals], until taken out |
///
/// Two calls are kept out of it, on purpose:
///
/// | Call | Why it is no request |
/// | --- | --- |
/// | `AccountMessages.openChat` | opening a chat reads the device's copy of it; the server is only told where the history that ships with the app ends, which a real one knows |
/// | `AccountCommands.draft` | a draft is on the device first: the chat's row shows it as the chat is left, reached or not, and nothing would send it again |
final class ChatServerRequests {
  /// Requests that take no time and are all answered, until told otherwise.
  ChatServerRequests();

  /// How long a request takes that [latencies] does not name.
  Duration latency = Duration.zero;

  /// How long the requests of a kind take, where not [latency].
  final Map<ChatServerRequest, Duration> latencies = {};

  /// Whether the server cannot be reached now; it always can until an
  /// account's connection says otherwise.
  bool Function() isCut = _never;

  /// The kinds of request the server refuses, each with the code it says.
  final Map<ChatServerRequest, String> refusals = {};

  /// How many requests went out to the server, whatever became of them.
  int get asked => _$asked.values.fold(0, (sum, count) => sum + count);

  /// [asked] by the kind of request; a kind never asked is not there.
  Map<ChatServerRequest, int> get askedByKind => Map.unmodifiable(_$asked);
  final Map<ChatServerRequest, int> _$asked = {};

  static bool _never() => false;

  /// What [ask] answers, for a seam of the backend: a server not reached is
  /// the seam's own exception ([unreachable]), and a refusal goes up as it is.
  static Future<T> reach<T>(
    Future<T> Function() ask,
    Exception Function(Object cause) unreachable,
  ) async {
    try {
      return await ask();
    } on ChatServerUnreachable catch (error, stackTrace) {
      Error.throwWithStackTrace(unreachable(error), stackTrace);
    }
  }

  /// The answer of [handler] to [request], run when it reaches the server.
  ///
  /// Throws [ChatServerUnreachable] when the server is not reached as the
  /// request goes out or while it is under way, and when it is gone before a
  /// [handler] that takes its own time is done (what was asked may then be
  /// done); [ChatServerRefused] for a refusal, which a [handler] may throw
  /// too.
  Future<T> answer<T>(
    ChatServerRequest request,
    FutureOr<T> Function() handler,
  ) async {
    if (isCut()) throw const ChatServerUnreachable();
    _$asked.update(request, (count) => count + 1, ifAbsent: () => 1);
    final latency = latencies[request] ?? this.latency;
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
      if (isCut()) throw const ChatServerUnreachable();
    }
    if (refusals[request] case final code?) throw ChatServerRefused(code);
    switch (handler()) {
      case final Future<T> answer:
        final late = await answer;
        if (isCut()) throw const ChatServerUnreachable();
        return late;
      case final answer:
        return answer;
    }
  }
}

/// The in-process server was not reached by a request.
final class ChatServerUnreachable implements Exception {
  /// The failure.
  const ChatServerUnreachable();

  @override
  String toString() => 'demo: the server is cut off';
}

/// The in-process server refused a request.
final class ChatServerRefused implements Exception {
  /// The refusal with [code].
  const ChatServerRefused(this.code);

  /// Why, as the server names it.
  final String code;

  @override
  String toString() => 'ChatServerRefused($code)';
}
