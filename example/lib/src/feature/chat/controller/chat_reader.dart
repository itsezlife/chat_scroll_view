import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:chat_scroll_view_example/src/feature/account/controller/account_sync.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_read_sink_account.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/account_notifications.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatReadGate, ChatReadTracker, UnreadBoundaryController;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

/// Reads one chat, from the moment its screen is there: whether the reader
/// sees it ([gate]), how far they have read ([baseline]), and the read marks
/// that follow.
///
/// It is older than the chat's session: while the chat still loads, its
/// notices are kept off the screen already, and an app hidden meanwhile is
/// known to the chat that opens. The session gives it the chat with [open]
/// and takes it back with [close].
///
/// Read marks move, and what scrolls by counts as seen, only while the gate is
/// open: a message that arrived at the tail while the app was hidden, or while
/// the chat was a preview over the chat list, is not read until the reader
/// sees it.
final class ChatReader {
  /// A reader of [chatId] as its screen stands now: in [preview], or null
  /// outside one, and its route the current one or not ([routeCurrent]).
  ///
  /// Its reads go to [accountSync] and [notifications], each null for an app
  /// without it; [self] is the user, whose own messages are no reads.
  /// [onHidden] runs when the app hides, after the gate closed and the read
  /// marks held back went: the app may not come back.
  ChatReader({
    required ChatId chatId,
    required SelfUser? Function() self,
    required AccountSync? accountSync,
    required AccountNotifications? notifications,
    ValueListenable<bool>? preview,
    bool routeCurrent = true,
    VoidCallback? onHidden,
  }) : gate = ChatReadGate(previewing: preview, routeCurrent: routeCurrent),
       _sink = ChatReadSink$Account(
         chatId: chatId,
         accountSync: accountSync,
         notifications: notifications,
       ) {
    _tracker = ChatReadTracker(
      baseline: baseline,
      gate: gate,
      sink: _sink,
      isSelfMessage: (message) => message.isFrom(self()?.id),
    );
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _tracker.appHidden();
        onHidden?.call();
      },
      onShow: _tracker.appShown,
    );
  }

  /// Open while the reader sees the chat.
  final ChatReadGate gate;

  /// The newest row counted as read, for the page-down's count: the read mark
  /// the chat opened with, moved by the page-down as the chat scrolls. Null
  /// until one is known.
  final ValueNotifier<int?> baseline = ValueNotifier(null);

  final ChatReadSink$Account _sink;
  late final ChatReadTracker _tracker;
  late final AppLifecycleListener _lifecycle;

  /// Where the chat's screen stands now; see the constructor.
  void update({
    required ValueListenable<bool>? preview,
    required bool routeCurrent,
  }) => gate
    ..previewing = preview
    ..routeCurrent = routeCurrent;

  /// Starts reading [chat] after the row [readMark]; null where none is known.
  /// [boundary] is the unread boundary of this open.
  void open(
    OpenedChat chat, {
    required int? readMark,
    required UnreadBoundaryController boundary,
  }) {
    _tracker.close();
    _sink.chat = chat;
    baseline.value = readMark;
    _tracker.open(
      chat.source,
      boundary: boundary,
      historyStale: chat.historyStale,
    );
  }

  /// Looks for the first unread message again: account sync lost track of the
  /// chat while it was opening.
  void lookForUnread() => _tracker.lookForUnread();

  /// Stops reading the chat; a read mark still held in the action log's delay
  /// goes now.
  void close() {
    _tracker.close();
    _sink
      ..flush()
      ..chat = null;
  }

  /// The chat's screen left.
  void dispose() {
    _lifecycle.dispose();
    _tracker.dispose();
    gate.dispose();
    baseline.dispose();
  }
}
