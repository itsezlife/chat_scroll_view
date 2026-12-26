import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/util/mapped_value_listenable.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_open_state.dart'
    show ChatOpenMissed;
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_reader.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_messages.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_center_band_store.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_open_position.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/foundation.dart';

/// How far the open chat is read: where it opens, its unread boundary, the
/// page-down control over both, and the reading position the device keeps.
///
/// What was read goes from here to the chat's [ChatReader], which sends it.
final class ChatSession$Reading {
  /// The reading of [chat], whose list [scroll] moves: puts it at the
  /// position the chat opens at, and gives it to [reader] until the chat
  /// closes. A send of [actions] clears the unread boundary. [store] keeps
  /// the reading position; [account] has the server's unread count, where it
  /// is synced. [missed] is what happened while the chat opened.
  ChatSession$Reading(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required ChatScrollController scroll,
    required ChatSession$Messages messages,
    required ChatActions actions,
    required ChatReader reader,
    required ChatCenterBandStore store,
    required Account account,
    required ChatOpenMissed missed,
  }) : _scroll = scroll {
    final OpenedChat(:source, :readMark, :position) = chat;
    final newest = source.newestKnownId;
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
    teardowns.add(() => actions.removeSentListener(boundary.clear));
    _jumpTo(position);
    // The read mark the reader still holds goes as the chat closes, after
    // the position is written.
    teardowns.add(reader.close);
    reader.open(
      chat,
      readMark: readMark != null && newest != null && readMark < newest
          ? readMark
          : null,
      boundary: boundary,
      isAtTail: scroll.isAtTail,
    );
    // The viewport has detached by the time this is freed; the keeper writes
    // where the reader was while it was attached.
    _$position = chat.outlivesLaunch
        ? teardowns.own<ChatReadingPositionKeeper>(
            ChatReadingPositionKeeper(
              store: store,
              chatKey: chat.chatId,
              saved: chat.centerBand,
              centerBand: scroll.centerBand,
              isAtTail: scroll.isAtTail,
              readMark: reader.baseline,
            ),
            (position) => position.dispose(),
          )
        : null;
    if (missed.historyStale) reader.lookForUnread();
    if (missed.readElsewhere) boundary.clear();
    final serverUnread = switch (account) {
      Account$Synced(:final sync) when chat.followsAccount => sync.unreadOf(
        chat.chatId,
      ),
      _ => null,
    };
    if (serverUnread != null) teardowns.add(serverUnread.dispose);
    // Last: where no read mark is known, it counts everything as seen.
    pageDown = teardowns.own(
      PageDownController(
        viewport: PageDownViewport.of(scroll),
        dataSource: source,
        baseline: reader.baseline,
        isSelfMessage: messages.isSelf,
        reading: reader.gate,
        serverUnread: serverUnread,
        onPress: _goToUnseenBoundary,
      ),
      (pageDown) => pageDown.dispose(),
    );
    _$pageDownShown = teardowns.own(
      pageDown.map((state) => state.isShown),
      (shown) => shown.dispose(),
    );
    _$pageDownCounted = teardowns.own(
      pageDown.map((state) => state.count > 0),
      (counted) => counted.dispose(),
    );
  }

  final ChatScrollController _scroll;

  /// Unread boundary of this open. Independent of the read mark: reading
  /// advances that, never the boundary.
  late final UnreadBoundaryController boundary;

  /// The page-down control: its count, and what a press does.
  late final PageDownController pageDown;

  /// Whether [pageDown] is on screen: it tells only as that changes, not
  /// with the count.
  ValueListenable<bool> get pageDownShown => _$pageDownShown;
  late final MappedValueListenable<PageDownState, bool> _$pageDownShown;

  /// Whether [pageDown] has a number on its badge.
  ValueListenable<bool> get pageDownCounted => _$pageDownCounted;
  late final MappedValueListenable<PageDownState, bool> _$pageDownCounted;

  // Keeps this chat's reading position; null for a chat whose history does
  // not outlive a relaunch.
  late final ChatReadingPositionKeeper? _$position;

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

  // Page-down goes to the unread boundary until its separator has been
  // seen, pending boundaries included; afterwards it goes to the newest
  // message. Whether it went to the boundary.
  bool _goToUnseenBoundary() {
    final fromId = boundary.unseenFromId;
    if (fromId == null) return false;
    unawaited(
      _scroll.animateTo(
        fromId,
        alignment: UnreadBoundaryController.rowAlignment,
        pixelOffset: UnreadBoundaryController.rowPixelOffset,
        highlight: false,
      ),
    );
    return true;
  }

  /// Writes the reading position now: the app may not come back.
  void flushPosition() => _$position?.flush();
}
