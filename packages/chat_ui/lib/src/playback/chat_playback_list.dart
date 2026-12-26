import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:flutter/foundation.dart' show Listenable;
import 'package:mpx_player/mpx_player.dart' show PlaybackEnd;

/// A list of the host that a player's queue goes through: a chat's shared
/// voices or music, or the results of a search.
///
/// It tells its listeners after every change of [entries]. The queue holds on
/// to it, so it lives while something plays from it, whatever screen shows it.
///
/// Fake: `FakeChatPlaybackList`, contract: `ChatPlaybackListContract`, in
/// `testing.dart`.
abstract interface class ChatPlaybackList implements Listenable {
  /// What is loaded, oldest first, each once.
  List<ChatPlaybackEntry> get entries;

  /// Whether there may be more past [end] of the [entries].
  bool hasMore(PlaybackEnd end);

  /// Loads more past [end] into the [entries]; completes once they have it,
  /// and fails when it could not be loaded.
  Future<void> loadMore(PlaybackEnd end);
}
