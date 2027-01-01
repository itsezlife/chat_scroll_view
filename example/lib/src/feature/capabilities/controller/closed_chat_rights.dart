import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:flutter/foundation.dart';

/// What the user may do in a chat that is closed, for what is still to be sent
/// there: the server's rights as they are now, and the wait of slow mode as the
/// chat left it.
final class ClosedChatRights {
  /// The rights [resolve] gives, over the [last] the open chat had. [now] is
  /// the clock slow mode is read at.
  ClosedChatRights({
    required ChatCapabilities last,
    required ValueGetter<ChatCapabilities> resolve,
    DateTime Function() now = DateTime.now,
  }) : _last = last,
       _resolve = resolve,
       _now = now;

  final ValueGetter<ChatCapabilities> _resolve;
  final DateTime Function() _now;
  ChatCapabilities _last;

  /// What the user may do there now.
  ///
  /// Nobody follows the sends of a closed chat: whether one is under way is
  /// the outbox's own to weigh.
  ChatCapabilities get value =>
      ChatCapabilitiesBinding.carried(_resolve(), held: _last, pending: false);

  /// Starts slow mode's wait from now, for a send the outbox accepted.
  void startInterval() {
    final rights = value;
    _last = switch (rights.slowMode) {
      final SlowMode$Active slow => rights.copyWith(
        slowMode: slow.copyWith(nextSendAt: _now().add(slow.interval)),
      ),
      SlowMode$None() => rights,
    };
  }
}
