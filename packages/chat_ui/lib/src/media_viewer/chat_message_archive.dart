import 'package:chat_scroll_view/chat_scroll_view.dart';

/// A chat's whole history read by id range, past what the viewport holds:
/// what a scan over the chat (its media lists, a text search) reads.
///
/// A data source that holds its history in memory implements it and reads
/// it without the latency its range fetch adds for the viewport; any other
/// source is read through its range fetch ([ChatMessageArchive.of]). The
/// bounds are a `ChatDataSource`'s own, so a source implements only
/// [messagesBetween].
abstract interface class ChatMessageArchive {
  /// The archive of [source]: the source itself when it is one, else its
  /// range fetch read in full chunks, as the fetch contract requires, with
  /// the rows it holds preferred over fetched ones (they carry live edits).
  ///
  /// The one place a source is asked what it can do: a scan never tests a
  /// source's class.
  static ChatMessageArchive of(ChatDataSource source) => switch (source) {
    final ChatMessageArchive archive => archive,
    _ => _FetchedArchive(source),
  };

  /// The lowest id of the chat, or null while it has none.
  int? get oldestKnownId;

  /// The highest id of the chat, or null while it has none.
  int? get newestKnownId;

  /// The messages whose ids are in `[fromId, toId]`, ascending; ids with no
  /// message (deleted, removed and waiting to collapse) are left out.
  Future<List<IChatMessage>> messagesBetween(int fromId, int toId);
}

// A source read through its range fetch. A fetch covers whole chunks
// (`ChatDataSource.fetchRange`): a part of one would make the engine mark
// the rest absent, so each chunk the range touches is fetched whole and cut
// to the range here.
final class _FetchedArchive implements ChatMessageArchive {
  _FetchedArchive(this._source);

  // The engine's chunk: 64 ids from a multiple of 64.
  static const int _chunkBits = 6;
  static const int _chunkSize = 1 << _chunkBits;

  final ChatDataSource _source;

  @override
  int? get oldestKnownId => _source.oldestKnownId;

  @override
  int? get newestKnownId => _source.newestKnownId;

  @override
  Future<List<IChatMessage>> messagesBetween(int fromId, int toId) async {
    if (toId < fromId) return const [];
    final removed = _source.pendingRemovalIds;
    final result = <IChatMessage>[];
    for (
      var chunk = fromId >> _chunkBits;
      chunk <= toId >> _chunkBits;
      chunk++
    ) {
      final first = chunk << _chunkBits;
      final last = first + _chunkSize - 1;
      final from = first < fromId ? fromId : first;
      final to = last > toId ? toId : last;
      final held = [for (var id = from; id <= to; id++) _source.getMessage(id)];
      final Map<int, IChatMessage> fetched;
      if (held.contains(null)) {
        final page = await _source.fetchRange(fromId: first, toId: last);
        fetched = {for (final message in page) message.id: message};
      } else {
        fetched = const {};
      }
      for (var id = from; id <= to; id++) {
        if (removed.contains(id)) continue;
        if (_source.getMessage(id) ?? fetched[id] case final message?) {
          result.add(message);
        }
      }
    }
    return result;
  }
}
