import 'dart:developer' as dev;
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_reading_position.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_open_position.dart';

/// Decides where a chat opens over its message source, from the read mark and
/// the reading position kept of it.
final class ChatOpenPositionResolver {
  /// Resolves over a message source; [isSelfMessage] says which of its
  /// messages are the signed-in user's, the same predicate the page-down's
  /// count uses.
  const ChatOpenPositionResolver(this._source, {required this.isSelfMessage});

  final ChatDataSource _source;

  /// Whether a message is the signed-in user's: it is never unread.
  final bool Function(IChatMessage message) isSelfMessage;

  /// The viewport's chunk size. [ChatDataSource.fetchRange] accepts only
  /// whole-chunk ranges.
  static const int _chunkSize = 64;

  /// Where to open the chat and which message carries the unread separator.
  ///
  /// With a [savedCenterBand] that [ChatReadingPositionPolicy.restores]
  /// (it does not lie past [storedLastRead]) the chat restores it: the
  /// result is a [ChatOpenPosition$CenterBand] whose pending boundary starts
  /// right after [storedLastRead] (clamped to
  /// [ChatDataSource.oldestKnownId]), or none when [storedLastRead] is `null`
  /// or at or past [ChatDataSource.newestKnownId]. The band's message goes
  /// through [anchorOf], so a message deleted since lands on the nearest
  /// older loaded one, keeping the band's offset (the viewport clamps it into
  /// the row). This path never fetches; the pending boundary resolves as its
  /// rows load.
  ///
  /// Otherwise the result is a [ChatOpenPosition$Message]. With an unread
  /// boundary (see [unreadBoundary]) the chat opens at it with
  /// [ChatOpenPosition.unreadBoundaryAlignment],
  /// [ChatOpenPosition.unreadBoundaryPixelOffset], and
  /// [ChatOpenPosition.unreadBoundaryTailFitFraction], so short unread content
  /// opens at the tail. Otherwise it opens at [anchorOf], with no
  /// tail-or-target fraction: at the tail with alignment `0`, or at the
  /// last-read message low in the band. A failed boundary fetch is logged and
  /// the chat opens without a boundary.
  Future<ChatOpenPosition> resolve({
    required int? storedLastRead,
    ChatCenterBand? savedCenterBand,
  }) async {
    if (savedCenterBand case final centerBand?
        when ChatReadingPositionPolicy.restores(
          centerBand,
          lastRead: storedLastRead,
        )) {
      final newest = _source.newestKnownId;
      final pendingFrom = switch ((storedLastRead, newest)) {
        (final lastRead?, final newest?) when lastRead < newest => math.max(
          lastRead + 1,
          _source.oldestKnownId ?? 0,
        ),
        _ => null,
      };
      return ChatOpenPosition.centerBand(
        centerBand: ChatCenterBand(
          messageId: switch (newest) {
            // Nothing known yet: the viewport fetches around the saved id.
            null => centerBand.messageId,
            _ => anchorOf(centerBand.messageId),
          },
          offsetFromMessageTop: centerBand.offsetFromMessageTop,
        ),
        pendingBoundaryFrom: pendingFrom,
      );
    }
    int? boundary;
    try {
      boundary = await unreadBoundary(storedLastRead);
    } on Object catch (error, stackTrace) {
      dev.log(
        'Unread boundary fetch failed; opening without an unread separator',
        name: 'chat_open',
        error: error,
        stackTrace: stackTrace,
      );
    }
    if (boundary != null) {
      return ChatOpenPosition.message(
        anchor: boundary,
        alignment: ChatOpenPosition.unreadBoundaryAlignment,
        unreadBoundary: boundary,
        tailFitFraction: ChatOpenPosition.unreadBoundaryTailFitFraction,
        pixelOffset: ChatOpenPosition.unreadBoundaryPixelOffset,
      );
    }
    final anchor = anchorOf(storedLastRead);
    return ChatOpenPosition.message(
      anchor: anchor,
      alignment: anchor == _source.newestKnownId
          ? 0.0
          : ChatOpenPosition.lastReadAlignment,
      unreadBoundary: null,
    );
  }

  /// The unread boundary for an open: the smallest id after [storedLastRead]
  /// whose message is not the signed-in user's ([isSelfMessage], the same
  /// predicate the scroll-to-bottom pill uses).
  ///
  /// `null` without a stored last-read, when it is at or past
  /// [ChatDataSource.newestKnownId], or when every message after it is own.
  ///
  /// Scans loaded messages in id order. At the first id that is not loaded,
  /// the whole chunk holding it is read with one [ChatDataSource.fetchRange]
  /// call; the result is not written into the cache. The scan then continues
  /// through loaded messages only and stops at the next unloaded id, so an
  /// open makes at most one fetch. A fetch error propagates.
  Future<int?> unreadBoundary(int? storedLastRead) async {
    final newest = _source.newestKnownId;
    if (storedLastRead == null || newest == null) return null;
    var fetched = false;
    var id = math.max(storedLastRead + 1, _source.oldestKnownId ?? 0);
    while (id <= newest) {
      final message = _source.getMessage(id);
      if (message != null) {
        if (!isSelfMessage(message)) return id;
        id++;
        continue;
      }
      if (fetched) return null;
      fetched = true;
      final chunkFirst = id - id % _chunkSize;
      final chunkLast = chunkFirst + _chunkSize - 1;
      final incoming = <int>[
        for (final message in await _source.fetchRange(
          fromId: chunkFirst,
          toId: chunkLast,
        ))
          if (message.id >= id &&
              message.id <= newest &&
              !isSelfMessage(message))
            message.id,
      ];
      if (incoming.isNotEmpty) return incoming.reduce(math.min);
      id = chunkLast + 1;
    }
    return null;
  }

  /// Resolves the message id to pass to [ChatScrollController.jumpTo] on open.
  ///
  /// Prefers [storedLastRead] when it still exists in the loaded cache;
  /// walks backward through loaded ids when the stored row was deleted;
  /// clamps to [ChatDataSource.oldestKnownId] /
  /// [ChatDataSource.newestKnownId] when boundaries are known.
  int anchorOf(int? storedLastRead) {
    final ChatDataSource(:newestKnownId, :oldestKnownId) = _source;
    if (newestKnownId == null) return 0;
    if (storedLastRead == null) return newestKnownId;
    if (storedLastRead >= newestKnownId) return newestKnownId;

    final oldest = oldestKnownId ?? 0;
    if (storedLastRead < oldest) return oldest;

    if (_source.getMessage(storedLastRead) != null) return storedLastRead;

    // Walk backward only through loaded messages to recover from a confirmed
    // deletion. If nothing in [oldest, storedLastRead) is loaded yet
    // (metadata-only connect), trust the stored id — the viewport fetch
    // loads the surrounding chunk on jumpTo.
    for (var id = storedLastRead - 1; id >= oldest; id--) {
      if (_source.getMessage(id) != null) return id;
    }
    return storedLastRead;
  }
}
