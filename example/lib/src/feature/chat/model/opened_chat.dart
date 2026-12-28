import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_open_window.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_open_position.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:flutter/foundation.dart';

/// One chat whose data is ready: its messages, where it opens, and what the
/// chat offers beside them, as values. Nothing here asks what kind of source
/// the messages come from.
///
/// It owns nothing: the outbox keeps [source] for the app's run, so a chat
/// opened and never shown needs no closing.
@immutable
final class OpenedChat {
  /// The chat as its repository read it.
  const OpenedChat({
    required this.chatId,
    required this.source,
    required this.outbox,
    required this.facts,
    required this.rights,
    required this.readMark,
    required this.position,
    required this.centerBand,
    required this.draft,
    required this.window,
    required this.outlivesLaunch,
    required this.followsAccount,
    required this.sendsReadMarks,
    required this.readElsewhere,
    required this.historyStale,
  });

  /// This chat, opened at [position].
  OpenedChat at(ChatOpenPosition position) => OpenedChat(
    chatId: chatId,
    source: source,
    outbox: outbox,
    facts: facts,
    rights: rights,
    readMark: readMark,
    position: position,
    centerBand: centerBand,
    draft: draft,
    window: window,
    outlivesLaunch: outlivesLaunch,
    followsAccount: followsAccount,
    sendsReadMarks: sendsReadMarks,
    readElsewhere: readElsewhere,
    historyStale: historyStale,
  );

  /// The chat, and the key of what the device keeps of it.
  final ChatId chatId;

  /// The chat's messages, with the rows the outbox had left to send. The
  /// outbox holds and frees it.
  final ChatDataSource source;

  /// The chat's side of the outbox, bound to [source] and restored: every
  /// chat sends, edits and deletes through it.
  final OutboxChat outbox;

  /// What the server says of the chat beside its messages, live: the
  /// member count, the slow mode, the documents the messages name. It opens with
  /// what the device kept, and the server's answer takes its place.
  final ValueListenable<ChatFactsState> facts;

  /// What the user may do in the chat, live: a change on the server is here
  /// at once, their removal from the chat among them.
  final ValueListenable<ChatRights> rights;

  /// The newest row read as the chat opened; null where no mark is known, or
  /// where none is kept ([sendsReadMarks]).
  final int? readMark;

  /// Where the chat opens, its unread boundary included.
  final ChatOpenPosition position;

  /// The reading position the store holds; null where it holds none.
  /// [position] says whether the open restores it.
  final ChatCenterBand? centerBand;

  /// The composer's unsent state the store holds; null where it holds none.
  final ComposerDraft? draft;

  /// Reads the rows the chat opens at from the device.
  final ChatOpenWindowSource window;

  /// Whether [chatId] names the same conversation at the next launch: its
  /// reading position and unsent text are then kept on the device. False for
  /// a history made anew each time, whose ids say nothing the next time.
  final bool outlivesLaunch;

  /// Whether account sync follows the chat: what is read here shows in the
  /// chat list at once, and the list has the chat's unread count.
  final bool followsAccount;

  /// Whether what is read here goes to a server: to the account's list, or to
  /// one that keeps the chat's read mark itself.
  final bool sendsReadMarks;

  /// Notifies when the user read the chat on another device.
  final Listenable readElsewhere;

  /// Notifies when account sync could not list what changed in the chat: the
  /// first unread message is to be looked for again.
  final Listenable historyStale;
}
