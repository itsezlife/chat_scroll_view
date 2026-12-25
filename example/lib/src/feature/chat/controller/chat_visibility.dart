import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/visible_chat.dart';
import 'package:chat_ui/chat_ui.dart' show ChatReadGate;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

/// Whether the reader sees the chat, from the moment its screen is there: the
/// app shown, the chat's route current and the chat not a preview ([gate]).
///
/// It is older than the chat's session: while the chat still loads, its
/// notices are kept off the screen already, and an app hidden meanwhile is
/// known to the chat that opens.
///
/// Read marks move, and what scrolls by counts as seen, only while the gate is
/// open: a message that arrived at the tail while the app was hidden, or while
/// the chat was a preview over the chat list, is not read until the reader
/// sees it.
final class ChatVisibility {
  /// The visibility of [chatId], told to [visibleChat] (null without
  /// notifications). [onHidden] runs when the app hides, after the gate
  /// closed: the app may not come back.
  ChatVisibility({
    required ChatId chatId,
    required VisibleChat? visibleChat,
    required VoidCallback onHidden,
  }) : _chatId = chatId,
       _visibleChat = visibleChat {
    gate.addListener(_report);
    _lifecycle = AppLifecycleListener(
      onHide: () {
        gate.appShown = false;
        onHidden();
      },
      // What shows now is seen: the gate opens and the read mark catches up
      // with it.
      onShow: () => gate.appShown = true,
    );
  }

  final ChatId _chatId;
  final VisibleChat? _visibleChat;
  late final AppLifecycleListener _lifecycle;

  /// Open while the reader sees the chat.
  final ChatReadGate gate = ChatReadGate();

  /// Where the chat's screen stands now: in [preview], or null outside one,
  /// and whether its route is the current one.
  void update({
    required ValueListenable<bool>? preview,
    required bool routeCurrent,
  }) {
    gate
      ..previewing = preview
      ..routeCurrent = routeCurrent;
    _report();
  }

  // The chat being read is the one no notice shows for.
  void _report() {
    if (gate.value) {
      _visibleChat?.shown(_chatId);
    } else {
      _visibleChat?.hidden(_chatId);
    }
  }

  /// The chat left the screen.
  void dispose() {
    _lifecycle.dispose();
    _visibleChat?.hidden(_chatId);
    gate
      ..removeListener(_report)
      ..dispose();
  }
}
