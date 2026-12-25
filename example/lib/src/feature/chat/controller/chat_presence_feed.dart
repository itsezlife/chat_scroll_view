import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/account/controller/account_presence.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// One open chat's own send actions: what the user does there, told to
/// the account's presence, which throttles it.
///
/// | The user | Presence hears |
/// | --- | --- |
/// | changes the composer's text, not editing, text left | typing |
/// | empties the composer | stopped (typing sends no cancel) |
/// | shows the sticker page | choosing a sticker, again every second while shown |
/// | hides it, or turns to another page | stopped (a sticker choice is cancelled) |
/// | sends a message ([messageSent]) | sent (windows reset, a choice cancelled) |
/// | leaves the chat ([dispose]) | stopped |
///
/// Whether actions go out at all (the saved chat, a channel, a quiet peer)
/// is the presence's own rule.
final class ChatPresenceFeed {
  /// The feed of [chat] from the composer ([text] changes, [hasText]
  /// reads it; nothing while [editing]'s value is not null) and the panel
  /// ([panel] changes, [stickersShown] reads it).
  ChatPresenceFeed({
    required this.presence,
    required this.chat,
    required Listenable text,
    required bool Function() hasText,
    required ValueListenable<Object?> editing,
    Listenable? panel,
    bool Function()? stickersShown,
  }) : _text = text,
       _hasText = hasText,
       _editing = editing,
       _panel = panel,
       _stickersShown = stickersShown {
    _text.addListener(_onText);
    _panel?.addListener(_onPanel);
    _onPanel();
  }

  /// The account's presence.
  final AccountPresence presence;

  /// The chat.
  final CachedChatId chat;

  final Listenable _text;
  final bool Function() _hasText;
  final ValueListenable<Object?> _editing;
  final Listenable? _panel;
  final bool Function()? _stickersShown;
  Timer? _$choosing;
  bool _$disposed = false;

  void _onText() {
    if (_$disposed || _editing.value != null) return;
    if (_hasText()) {
      presence.userActed(chat, SendActionKind.typing);
    } else {
      presence.presence.userStopped(chat);
    }
  }

  void _onPanel() {
    if (_$disposed) return;
    final shown = _stickersShown?.call() ?? false;
    if (shown == (_$choosing != null)) return;
    if (shown) {
      void choose() => presence.userActed(chat, SendActionKind.choosingSticker);
      choose();
      // The throttle passes one per its window; the tick keeps the choice
      // alive on the receivers while the page stays.
      _$choosing = Timer.periodic(const Duration(seconds: 1), (_) => choose());
    } else {
      _$choosing?.cancel();
      _$choosing = null;
      presence.presence.userStopped(chat);
    }
  }

  /// The user sent a message to the chat.
  void messageSent() {
    if (_$disposed) return;
    presence.presence.messageSent(chat);
  }

  /// The user left the chat: anything ongoing stops.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _text.removeListener(_onText);
    _panel?.removeListener(_onPanel);
    _$choosing?.cancel();
    presence.presence.userStopped(chat);
  }
}
