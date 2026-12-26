import 'package:chat_ui/src/full_player/full_player_seams.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackItem;

/// A [PlayerCast] a test sets.
final class FakePlayerCast implements PlayerCast {
  @override
  final ValueNotifier<PlayerCastState> state = ValueNotifier(
    const PlayerCastState.unavailable(),
  );

  /// The items a device was asked for, in order.
  final List<PlaybackItem> chosen = [];

  @override
  void choose(PlaybackItem item) => chosen.add(item);
}
