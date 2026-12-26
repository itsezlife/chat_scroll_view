import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:chat_ui/src/playback/chat_playback_list.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:mpx_player/mpx_player.dart' show PlaybackEnd;

/// A [ChatPlaybackList] a test fills.
final class FakeChatPlaybackList
    with ChangeNotifier
    implements ChatPlaybackList {
  /// A list of [entries], oldest first, with what is still to be loaded:
  /// [older], the nearest page first, and [newer] likewise.
  FakeChatPlaybackList(
    this._entries, {
    List<List<ChatPlaybackEntry>> older = const [],
    List<List<ChatPlaybackEntry>> newer = const [],
  }) : _waiting = {
         PlaybackEnd.oldest: [...older],
         PlaybackEnd.newest: [...newer],
       };

  List<ChatPlaybackEntry> _entries;
  final Map<PlaybackEnd, List<List<ChatPlaybackEntry>>> _waiting;

  /// What the next load fails with; used up by it.
  Exception? failNext;

  /// Every load asked for, in order.
  final List<PlaybackEnd> loads = [];

  /// Whether someone listens.
  bool get isHeard => hasListeners;

  @override
  List<ChatPlaybackEntry> get entries => List.unmodifiable(_entries);

  set entries(List<ChatPlaybackEntry> value) {
    _entries = [...value];
    notifyListeners();
  }

  @override
  bool hasMore(PlaybackEnd end) => _waiting[end]!.isNotEmpty;

  @override
  Future<void> loadMore(PlaybackEnd end) async {
    loads.add(end);
    if (failNext case final error?) {
      failNext = null;
      throw error;
    }
    final waiting = _waiting[end]!;
    if (waiting.isEmpty) return;
    final page = waiting.removeAt(0);
    entries = switch (end) {
      PlaybackEnd.oldest => [...page, ..._entries],
      PlaybackEnd.newest => [..._entries, ...page],
    };
  }
}
