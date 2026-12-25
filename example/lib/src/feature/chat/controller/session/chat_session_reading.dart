import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/util/mapped_value_listenable.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_open_state.dart'
    show ChatOpenMissed;
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_reading_position.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_messages.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/unread_boundary_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_center_band_store.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_open_position.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/account_notifications.dart';
import 'package:content_model/content_model.dart' show ChatSummary;
import 'package:flutter/foundation.dart';

/// How far the open chat is read: where it opens, its unread boundary, the
/// read mark, and the reading position the device keeps.
///
/// Read marks move only while the chat can be seen ([gate]: the app shown,
/// the chat's page on top, not a preview), and only up to rows the reader has
/// seen.
final class ChatSession$Reading {
  /// The reading of [chat], whose list [scroll] moves: puts it at the
  /// position the chat opens at. [store] keeps the reading position; a read
  /// goes to the account through [accountSync] and [notifications], each null
  /// for an app without it. A send of [actions] clears the unread
  /// boundary. [missed] is what happened while the chat opened.
  ChatSession$Reading(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required ChatScrollController scroll,
    required ChatSession$Messages messages,
    required ChatActions actions,
    required this.gate,
    required ChatCenterBandStore store,
    required AccountSync? accountSync,
    required AccountNotifications? notifications,
    required ChatOpenMissed missed,
  }) : _chat = chat,
       _scroll = scroll,
       _messages = messages,
       _accountSync = accountSync,
       _notifications = notifications {
    final OpenedChat(:source, :readMark, :position) = chat;
    final newest = source.newestKnownId;
    // The baseline the chat opens with is where its reads start from,
    // not a read itself.
    _$sent = readMark != null && newest != null && readMark < newest
        ? readMark
        : null;
    lastSeen = teardowns.own(
      ValueNotifier(_$sent),
      (lastSeen) => lastSeen.dispose(),
    );
    boundary = teardowns.own(
      UnreadBoundaryController(
        dataSource: source,
        controller: scroll,
        isSelfMessage: messages.isSelf,
        readElsewhere: chat.readElsewhere,
        boundary: switch (position) {
          ChatOpenPosition$Message(:final unreadBoundary) => unreadBoundary,
          ChatOpenPosition$CenterBand() => null,
        },
      ),
      (boundary) => boundary.dispose(),
    );
    // A send clears the unread boundary of the open it was sent from.
    actions.addSentListener(boundary.clear);
    serverUnread = chat.followsAccount
        ? accountSync?.unreadOf(chat.chatId)
        : null;
    if (serverUnread case final unread?) teardowns.add(unread.dispose);
    _jumpTo(position);
    // A read mark still held in the action log's delay goes as the chat
    // closes, after the position is written.
    teardowns.add(flushReadMark);
    // The viewport has detached by the time this is freed; the keeper writes
    // where the reader was while it was attached.
    _$position = chat.outlivesLaunch
        ? teardowns.own<ChatReadingPositionKeeper>(
            ChatReadingPositionKeeper(
              store: store,
              chatId: chat.chatId,
              saved: chat.centerBand,
              centerBand: scroll.centerBand,
              isAtTail: scroll.isAtTail,
              readMark: lastSeen,
            ),
            (position) => position.dispose(),
          )
        : null;
    lastSeen.addListener(_onSeen);
    teardowns.add(() => lastSeen.removeListener(_onSeen));
    gate.addListener(_onGate);
    teardowns.add(() => gate.removeListener(_onGate));
    chat.historyStale.addListener(_onHistoryStale);
    teardowns.add(() => chat.historyStale.removeListener(_onHistoryStale));
    if (missed.historyStale) _onHistoryStale();
    if (missed.readElsewhere) boundary.clear();
  }

  // The most rows one read counts off the chat list's unread count.
  static const int _readCountSpan = 4096;

  final OpenedChat _chat;
  final ChatScrollController _scroll;
  final ChatSession$Messages _messages;
  final AccountSync? _accountSync;
  final AccountNotifications? _notifications;

  /// Whether the reader sees the chat.
  final ValueListenable<bool> gate;

  /// Highest message id counted as read, for the page-down's count. Seeded to
  /// the stored last-read on an off-tail open; the page-down advances it
  /// while the chat scrolls. Null until one is known.
  late final ValueNotifier<int?> lastSeen;

  /// Unread boundary of this open. Independent of [lastSeen]: reading
  /// advances that, never the boundary.
  late final UnreadBoundaryController boundary;

  /// The server's unread count of this chat, for the page-down counter
  /// (account sync's; null for a chat not on it).
  late final MappedValueListenable<List<ChatSummary>, int?>? serverUnread;

  // Keeps this chat's reading position; null for a chat whose history does
  // not outlive a relaunch.
  late final ChatReadingPositionKeeper? _$position;

  // The row up to which the chat has sent its read mark, or the baseline
  // it opened with (the read mark it opened at, or what the page-down
  // seeded as seen when none was known): only a move past it is a read.
  int? _$sent;

  void _jumpTo(ChatOpenPosition position) {
    switch (position) {
      case ChatOpenPosition$Message(
        :final anchor,
        :final alignment,
        :final tailFitFraction,
        :final pixelOffset,
      ):
        _scroll.jumpTo(
          anchor,
          alignment: alignment,
          tailFitFraction: tailFitFraction,
          pixelOffset: pixelOffset,
        );
      case ChatOpenPosition$CenterBand(
        :final centerBand,
        :final pendingBoundaryFrom,
      ):
        if (pendingBoundaryFrom case final fromId?) {
          boundary.setPendingBoundary(fromId);
        }
        _scroll.jumpToCenterBand(
          centerBand.messageId,
          centerBand.offsetFromMessageTop,
        );
    }
  }

  /// Page-down goes to the unread boundary until its separator has been
  /// seen, pending boundaries included; afterwards it goes to the newest
  /// message. Whether it went to the boundary.
  bool pageDownToUnseenBoundary() {
    final fromId = boundary.unseenFromId;
    if (fromId == null) return false;
    unawaited(
      _scroll.animateTo(
        fromId,
        alignment: ChatOpenPosition.unreadBoundaryAlignment,
        pixelOffset: ChatOpenPosition.unreadBoundaryPixelOffset,
        highlight: false,
      ),
    );
    return true;
  }

  /// Writes the reading position now: the app may not come back.
  void flushPosition() => _$position?.flush();

  /// Sends a read mark still held in the action log's delay.
  void flushReadMark() {
    if (_chat.sendsReadMarks) _chat.outbox.binding.flushActions();
  }

  // The gate opened (the app shown again, the route back on top, the
  // preview expanded): what shows now is seen.
  void _onGate() {
    if (gate.value) _onSeen();
  }

  // The server-backed chat keeps the read mark: each move goes to the
  // action log, which holds a burst for a moment, sends the highest, and
  // keeps it across a lost connection or a restart.
  //
  // A chat on account sync puts its read mark at the server's id of the
  // newest message read, and the chat list shows the read at once (the
  // account's local changes), before the server has it. The baseline
  // the chat opens with is not a read: an unknown read mark is seeded with
  // the newest message as seen for the page-down's count, and sending it
  // would read the whole chat at its open.
  void _onSeen() {
    final baseline = lastSeen.value;
    if (baseline == null) {
      _$sent = null;
      return;
    }
    final sent = _$sent;
    if (sent == null) {
      _$sent = baseline;
      return;
    }
    if (baseline <= sent || _chat.source.newestKnownId == null) return;
    if (!gate.value || !_chat.sendsReadMarks) return;
    final chatId = _chat.chatId;
    final binding = _chat.outbox.binding;
    final upTo = binding.serverReadMarkAt(baseline);
    final read = _readIncoming(sent, baseline, serverIdOf: binding.serverIdOf);
    _$sent = baseline;
    _chat.outbox.markRead(upTo);
    _accountSync?.localChanges.put(
      chatId,
      ChatListLocalChange.readUpTo(upTo, read: read),
    );
    // The read's notifications go at once too, not when the server's read
    // comes back.
    _notifications?.notifications.readHere(chatId, upTo);
  }

  // The server ids of the incoming messages among the rows after [from] up
  // to [to] the chat holds: what a read from [from] to [to] took off the
  // chat's unread count. A read that jumps far (to the tail of a long
  // backlog) counts the rows it can hold; the server's count corrects the
  // rest.
  Set<int> _readIncoming(
    int from,
    int to, {
    required int Function(int id) serverIdOf,
  }) => {
    for (var id = math.max(from + 1, to - _readCountSpan); id <= to; id++)
      if (_chat.source.getMessage(id) case final message?
          when !_messages.isSelf(message))
        serverIdOf(id),
  };

  // Account sync could not list what changed in the chat: the boundary
  // goes back to the first unread message after the read mark, found as
  // its row loads.
  void _onHistoryStale() {
    final from = switch (lastSeen.value) {
      final mark? => mark + 1,
      null => _chat.source.newestKnownId,
    };
    if (from != null) boundary.setPendingBoundary(from);
  }
}
