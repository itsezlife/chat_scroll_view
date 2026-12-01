import 'dart:async';

import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/diagnostics/chat_diagnostics.dart';
import 'package:content_model/src/diagnostics/chat_event.dart';
import 'package:meta/meta.dart';

/// One change of a chat the server reports since a cursor, in the order it
/// happened.
@immutable
sealed class MessageChange {
  /// The message [message] was sent or edited: its row as it is now.
  const factory MessageChange.upsert(CachedMessage message) =
      MessageChange$Upsert;

  /// The message [id] was deleted.
  const factory MessageChange.delete(int id) = MessageChange$Delete;

  const MessageChange._();

  /// The message the change is about.
  int get id;
}

/// [MessageChange.upsert].
final class MessageChange$Upsert extends MessageChange {
  /// See [MessageChange.upsert].
  const MessageChange$Upsert(this.message) : super._();

  /// The message's row as it is now.
  final CachedMessage message;

  @override
  int get id => message.id;
}

/// [MessageChange.delete].
final class MessageChange$Delete extends MessageChange {
  /// See [MessageChange.delete].
  const MessageChange$Delete(this.id) : super._();

  @override
  final int id;
}

/// What the server answers a catch-up request of one chat.
@immutable
sealed class MessageChanges {
  /// Every change of the chat since the cursor asked with, in order, and
  /// the [cursor] that follows the last of them (the same one when there
  /// were none, or a later one).
  const factory MessageChanges.since(
    List<MessageChange> changes, {
    required String cursor,
  }) = MessageChanges$Since;

  /// The server cannot list what changed since the cursor: there was none,
  /// it is older than what the server keeps (deletes are forgotten after a
  /// while), or too much changed. [cursor] is the server's present one.
  const factory MessageChanges.tooFar({required String cursor}) =
      MessageChanges$TooFar;

  const MessageChanges._();

  /// The cursor to ask from next time.
  String get cursor;
}

/// [MessageChanges.since].
final class MessageChanges$Since extends MessageChanges {
  /// See [MessageChanges.since].
  const MessageChanges$Since(this.changes, {required this.cursor}) : super._();

  /// The changes, oldest first.
  final List<MessageChange> changes;

  @override
  final String cursor;
}

/// [MessageChanges.tooFar].
final class MessageChanges$TooFar extends MessageChanges {
  /// See [MessageChanges.tooFar].
  const MessageChanges$TooFar({required this.cursor}) : super._();

  @override
  final String cursor;
}

/// Thrown by a [MessageChangesSource] that could not reach the server (no
/// connection, a timeout, a transient server error): the catch-up stops
/// and runs again on the next reconnect.
final class MessageChangesUnreachable implements Exception {
  /// The failure, with the transport's [cause].
  const MessageChangesUnreachable([this.cause]);

  /// What the transport reported.
  final Object? cause;

  @override
  String toString() => 'MessageChangesUnreachable($cause)';
}

/// The server side of a catch-up: what changed in a chat since a cursor.
abstract interface class MessageChangesSource {
  /// The changes of [chat] since [cursor] (null when the device has none:
  /// the server answers [MessageChanges.tooFar] with its present cursor).
  ///
  /// Throws [MessageChangesUnreachable] when the server cannot be reached;
  /// any other throw is the server refusing or failing.
  Future<MessageChanges> changesSince(CachedChatId chat, String? cursor);
}

/// How one chat's catch-up ended.
@immutable
sealed class CatchUpOutcome {
  /// Changes were written to the cache: [upserted] messages stored, [deleted]
  /// ones tombstoned.
  const factory CatchUpOutcome.applied({
    required Set<int> upserted,
    required Set<int> deleted,
  }) = CatchUpOutcome$Applied;

  /// The server refused or failed, or the cache could not be written;
  /// nothing changed past what was written, the cursor did not move, and
  /// the next reconnect tries again.
  const factory CatchUpOutcome.failed(Object error) = CatchUpOutcome$Failed;

  const CatchUpOutcome._();

  /// Nothing changed since the cursor.
  static const CatchUpOutcome upToDate = CatchUpOutcome$UpToDate._();

  /// The server could not say what changed: every row is kept and is stale
  /// until it is shown again (and refreshed then).
  static const CatchUpOutcome tooFar = CatchUpOutcome$TooFar._();

  /// The server was not reached; nothing changed, and the next reconnect
  /// tries again.
  static const CatchUpOutcome unreachable = CatchUpOutcome$Unreachable._();
}

/// [CatchUpOutcome.applied].
final class CatchUpOutcome$Applied extends CatchUpOutcome {
  /// See [CatchUpOutcome.applied].
  const CatchUpOutcome$Applied({required this.upserted, required this.deleted})
    : super._();

  /// The messages stored.
  final Set<int> upserted;

  /// The messages tombstoned.
  final Set<int> deleted;

  @override
  bool operator ==(Object other) =>
      other is CatchUpOutcome$Applied &&
      _sameSet(other.upserted, upserted) &&
      _sameSet(other.deleted, deleted);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(upserted),
    Object.hashAllUnordered(deleted),
  );

  static bool _sameSet(Set<int> a, Set<int> b) =>
      a.length == b.length && a.containsAll(b);

  @override
  String toString() =>
      'CatchUpOutcome.applied(${upserted.length} stored, '
      '${deleted.length} deleted)';
}

/// [CatchUpOutcome.upToDate].
final class CatchUpOutcome$UpToDate extends CatchUpOutcome {
  const CatchUpOutcome$UpToDate._() : super._();

  @override
  String toString() => 'CatchUpOutcome.upToDate';
}

/// [CatchUpOutcome.tooFar].
final class CatchUpOutcome$TooFar extends CatchUpOutcome {
  const CatchUpOutcome$TooFar._() : super._();

  @override
  String toString() => 'CatchUpOutcome.tooFar';
}

/// [CatchUpOutcome.unreachable].
final class CatchUpOutcome$Unreachable extends CatchUpOutcome {
  const CatchUpOutcome$Unreachable._() : super._();

  @override
  String toString() => 'CatchUpOutcome.unreachable';
}

/// [CatchUpOutcome.failed].
final class CatchUpOutcome$Failed extends CatchUpOutcome {
  /// See [CatchUpOutcome.failed].
  const CatchUpOutcome$Failed(this.error) : super._();

  /// What failed.
  final Object error;

  @override
  String toString() => 'CatchUpOutcome.failed($error)';
}

/// The operations of the `navigation` diagnostics events a [MessageCatchUp]
/// emits, correlated by chat. Ids and counts only.
enum MessageCatchUpOp implements DiagnosticOp {
  /// One chat's catch-up ended: `outcome` (`applied`, `upToDate`, `tooFar`,
  /// `unreachable`, `failed`), and `upserted` / `deleted` counts when
  /// applied. Debug, info when unreachable, warning (with the error) when
  /// failed.
  caughtUp,
}

/// Catches the device's [MessageCache] up with the server after a
/// reconnect: for each chat it asks [server] what changed since the chat's
/// cursor, writes the changes, then the new cursor.
///
/// ## Outcomes
///
/// | The server answers | The cache | The cursor | [CatchUpOutcome] |
/// | --- | --- | --- | --- |
/// | changes | each message's last change: stored ([MessageCache.put]) or tombstoned ([MessageCache.delete]) | the answer's, written after the rows | `applied` |
/// | no changes | untouched | the answer's | `upToDate` |
/// | too far (no cursor, one too old, too much changed) | untouched: rows kept, stale until shown | the server's present one | `tooFar` |
/// | not reached (offline mid-catch-up) | untouched | kept | `unreachable`, and the chats after it are not asked (`unreachable` too) |
/// | a refusal or a server error | untouched | kept | `failed` |
/// | the cache cannot be written | what was written stays | kept | `failed` |
///
/// The rows are written before the cursor, so a catch-up cut short between
/// the two asks again from the old cursor and writes the same rows again,
/// which changes nothing. "Too far" keeps every row instead of wiping the
/// chat: a source answering from the cache refreshes each span it shows,
/// so a stale row is revalidated when it is seen, and the chat still reads
/// offline meanwhile.
///
/// ## Followers
///
/// An open chat [follow]s its own chat and hears each outcome after it is
/// written, to bring what it shows up to date.
///
/// ## Runs
///
/// One at a time: a [run] asked while another runs waits for it, so a
/// chat's cursor is never written by two runs at once.
final class MessageCatchUp {
  /// Catches [cache] up from [server].
  MessageCatchUp({
    required MessageCache cache,
    required MessageChangesSource server,
  }) : _cache = cache,
       _server = server;

  final MessageCache _cache;
  final MessageChangesSource _server;
  final Map<CachedChatId, List<void Function(CatchUpOutcome)>> _$followers = {};
  Future<void> _$runs = Future<void>.value();

  /// Calls [listener] with each outcome of [chat] from here on; the
  /// returned function stops it.
  void Function() follow(
    CachedChatId chat,
    void Function(CatchUpOutcome outcome) listener,
  ) {
    final listeners = _$followers.putIfAbsent(chat, () => []);
    final entry = listener;
    listeners.add(entry);
    return () {
      listeners.remove(entry);
      if (listeners.isEmpty && identical(_$followers[chat], listeners)) {
        _$followers.remove(chat);
      }
    };
  }

  /// Catches [chats] up, one after another, and answers each one's outcome.
  /// Never throws.
  Future<Map<CachedChatId, CatchUpOutcome>> run(Iterable<CachedChatId> chats) {
    final list = chats.toList(growable: false);
    final result = _$runs.then((_) => _run(list));
    _$runs = result.then((_) {});
    return result;
  }

  Future<Map<CachedChatId, CatchUpOutcome>> _run(
    List<CachedChatId> chats,
  ) async {
    final outcomes = <CachedChatId, CatchUpOutcome>{};
    var reachable = true;
    for (final chat in chats) {
      final outcome = reachable
          ? await _catchUp(chat)
          : CatchUpOutcome.unreachable;
      if (outcome == CatchUpOutcome.unreachable) reachable = false;
      outcomes[chat] = outcome;
      _report(chat, outcome);
      for (final listener in List.of(_$followers[chat] ?? const [])) {
        listener(outcome);
      }
    }
    return outcomes;
  }

  Future<CatchUpOutcome> _catchUp(CachedChatId chat) async {
    final MessageChanges answer;
    try {
      answer = await _server.changesSince(chat, await _cache.readCursor(chat));
    } on MessageChangesUnreachable {
      return CatchUpOutcome.unreachable;
    } on Object catch (error) {
      return CatchUpOutcome.failed(error);
    }
    try {
      switch (answer) {
        case MessageChanges$TooFar(:final cursor):
          await _cache.writeCursor(chat, cursor);
          return CatchUpOutcome.tooFar;
        case MessageChanges$Since(:final changes, :final cursor):
          // Each message's last change wins: a delete then a send of the
          // same id (an id reused) stores the message.
          final last = <int, MessageChange>{
            for (final change in changes) change.id: change,
          };
          final upserted = [
            for (final change in last.values)
              if (change case MessageChange$Upsert(:final message)) message,
          ];
          final deleted = [
            for (final change in last.values)
              if (change case MessageChange$Delete(:final id)) id,
          ];
          if (upserted.isNotEmpty) await _cache.put(chat, upserted);
          if (deleted.isNotEmpty) await _cache.delete(chat, deleted);
          await _cache.writeCursor(chat, cursor);
          return last.isEmpty
              ? CatchUpOutcome.upToDate
              : CatchUpOutcome.applied(
                  upserted: {for (final message in upserted) message.id},
                  deleted: deleted.toSet(),
                );
      }
    } on Object catch (error) {
      return CatchUpOutcome.failed(error);
    }
  }

  static void _report(CachedChatId chat, CatchUpOutcome outcome) {
    final (level, name, error) = switch (outcome) {
      CatchUpOutcome$Applied() => (ChatEventLevel.debug, 'applied', null),
      CatchUpOutcome$UpToDate() => (ChatEventLevel.debug, 'upToDate', null),
      CatchUpOutcome$TooFar() => (ChatEventLevel.info, 'tooFar', null),
      CatchUpOutcome$Unreachable() => (
        ChatEventLevel.info,
        'unreachable',
        null,
      ),
      CatchUpOutcome$Failed(:final error) => (
        ChatEventLevel.warning,
        'failed',
        error,
      ),
    };
    ChatDiagnostics.current.emit(
      level,
      ChatEventCategory.navigation,
      MessageCatchUpOp.caughtUp,
      correlation: ChatCorrelation(chatId: chat),
      error: error,
      fields: () => {
        'outcome': name,
        if (outcome case CatchUpOutcome$Applied(
          :final upserted,
          :final deleted,
        )) ...{
          'upserted': upserted.length,
          'deleted': deleted.length,
        },
      },
    );
  }
}
