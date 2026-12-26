import 'package:chat_ui/src/player/player_bar_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackItemKey;

/// Resolves a press on the player bar for one open chat: an item of that chat
/// is shown in it; everything else, another chat's item, one the chat cannot
/// name, the full player, is the navigator's.
///
/// ```dart
/// bar.addOpenListener(
///   PlayerBarChatOpener<int>(
///     owner: chat.playbackOwner,
///     messageOf: (key) => int.tryParse(key.id),
///     reveal: (id) => scroll.animateTo(id, highlight: true),
///     elsewhere: router.openFromPlayer,
///   ).call,
/// );
/// ```
@immutable
final class PlayerBarChatOpener<M extends Object> {
  /// The opener of the chat that plays as [owner].
  const PlayerBarChatOpener({
    required this.owner,
    required this.messageOf,
    required this.reveal,
    required this.elsewhere,
  });

  /// The chat's name in the keys of its items, the account's part included.
  final String owner;

  /// The message an item of the chat is in, null where it is unknown.
  final M? Function(PlaybackItemKey key) messageOf;

  /// Brings a message of the chat into view and marks it.
  final ValueChanged<M> reveal;

  /// Goes anywhere else.
  final ValueChanged<PlayerBarDestination> elsewhere;

  /// Goes to [destination].
  void call(PlayerBarDestination destination) {
    final message = switch (destination) {
      PlayerBarDestination$Item(:final item) when item.key.owner == owner =>
        messageOf(item.key),
      _ => null,
    };
    message == null ? elsewhere(destination) : reveal(message);
  }
}
