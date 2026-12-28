import 'dart:async';

import 'package:chat_ui/src/player/player_bar_facts.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_player/mpx_player.dart';

/// What the user can do with a track beside playing it.
enum FullPlayerAction {
  /// Send its message on.
  forward,

  /// Give its file to another app.
  share,

  /// Keep its file.
  save,

  /// Go to its message.
  showInChat,
}

/// Whether an action is open for [item], as that changes: what the user may do
/// in its chat, whether its file is there.
typedef FullPlayerGate = ValueListenable<bool> Function(PlaybackItem item);

/// Does [action] with [item]. While what it returns is not done, no other
/// action is asked for.
typedef FullPlayerActionHandler =
    FutureOr<void> Function(FullPlayerAction action, PlaybackItem item);

/// The part of a queue that is loaded, as a list shows it.
///
/// [FullPlayerWindow.of] has one for the queues of the shared player; a host
/// with a queue of its own implements this.
abstract interface class FullPlayerWindow {
  /// The window of [queue], or null for a queue that shows none.
  static FullPlayerWindow? of(PlaybackQueue queue) => switch (queue) {
    final PlaybackSourceQueue queue => _SourceWindow(queue),
    final PlaybackList queue => _ListWindow(queue),
    _ => null,
  };

  /// The items, next to each other.
  List<PlaybackItem> get items;

  /// Whether [items] are in time order, oldest first. Otherwise they are in
  /// the order they play, and are shown so.
  bool get isByTime;

  /// What lies past the [items] at [end]; the last of a list that is not
  /// [isByTime] is its newest.
  PlaybackSide sideOf(PlaybackEnd end);

  /// Loads one page more at [end], also when the last one failed. The queue
  /// tells its listeners.
  void loadMore(PlaybackEnd end);
}

final class _SourceWindow implements FullPlayerWindow {
  const _SourceWindow(this._queue);

  final PlaybackSourceQueue _queue;

  @override
  List<PlaybackItem> get items => _queue.items;

  @override
  bool get isByTime => true;

  @override
  PlaybackSide sideOf(PlaybackEnd end) => _queue.sideOf(end);

  @override
  void loadMore(PlaybackEnd end) => _queue.loadMore(end);
}

final class _ListWindow implements FullPlayerWindow {
  const _ListWindow(this._queue);

  final PlaybackList _queue;

  @override
  List<PlaybackItem> get items => _queue.items;

  @override
  bool get isByTime => false;

  @override
  PlaybackSide sideOf(PlaybackEnd end) => PlaybackSide.end;

  @override
  void loadMore(PlaybackEnd end) {}
}

/// Finds what a list shows of a queue; null for nothing.
typedef FullPlayerWindowOf = FullPlayerWindow? Function(PlaybackQueue queue);

/// Whether a track matches what the user searches for. A host with another
/// rule implements this.
abstract interface class FullPlayerMatch {
  /// Whether [facts] match [query], which has text and no space around it.
  bool matches(String query, PlayerBarFacts facts);
}

/// The query is part of the file's name, the title or the performer, whatever
/// the case.
@immutable
final class FullPlayerMatch$Contains implements FullPlayerMatch {
  /// The rule. With [transliterate] the query is looked for in the other
  /// script too; it answers null for a text it has nothing for.
  const FullPlayerMatch$Contains({this.transliterate});

  /// Writes a query in the other script.
  final String? Function(String query)? transliterate;

  @override
  bool matches(String query, PlayerBarFacts facts) {
    final queries = [query, ?transliterate?.call(query)];
    final PlayerBarFacts(:title, :performer, :fileName) = facts;
    for (final text in [?fileName, ?performer, ?title]) {
      final lower = text.toLowerCase();
      if (queries.any((query) => lower.contains(query.toLowerCase()))) {
        return true;
      }
    }
    return false;
  }
}

/// Where a track sounds, as the cast control shows it.
@immutable
sealed class PlayerCastState {
  const PlayerCastState();

  /// There is no device: the control is not shown.
  const factory PlayerCastState.unavailable() = PlayerCastState$Unavailable;

  /// There are devices to choose from.
  const factory PlayerCastState.available() = PlayerCastState$Available;

  /// It sounds on [device].
  const factory PlayerCastState.connected(String device) =
      PlayerCastState$Connected;
}

/// See [PlayerCastState.unavailable].
final class PlayerCastState$Unavailable extends PlayerCastState {
  /// There is no device.
  const PlayerCastState$Unavailable();
}

/// See [PlayerCastState.available].
final class PlayerCastState$Available extends PlayerCastState {
  /// There are devices.
  const PlayerCastState$Available();
}

/// See [PlayerCastState.connected].
final class PlayerCastState$Connected extends PlayerCastState {
  /// It sounds on [device].
  const PlayerCastState$Connected(this.device);

  /// The name of the device.
  final String device;

  @override
  bool operator ==(Object other) =>
      other is PlayerCastState$Connected && other.device == device;

  @override
  int get hashCode => device.hashCode;
}

/// The seam to a host that can play on another device. A host without one
/// gives none, and the full player has no control for it.
///
/// Fake: `FakePlayerCast`, contract: `PlayerCastContract`, in `testing.dart`.
abstract interface class PlayerCast {
  /// Whether there is a device, and which one is used.
  ValueListenable<PlayerCastState> get state;

  /// The user wants to choose where [item] sounds: the host shows the devices.
  void choose(PlaybackItem item);
}
