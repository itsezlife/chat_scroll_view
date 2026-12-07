import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:chat_outbox/src/message/outgoing_message.dart';
import 'package:chat_outbox/src/message/outgoing_status.dart';
import 'package:chat_outbox/src/outbox/chat_outbox.dart';
import 'package:content_model/content_model.dart'
    show CachedChatId, SyncCommit, SyncEcho, SyncEngine, SyncUpdate$ReadOutbox;
import 'package:flutter/foundation.dart';

/// What the outbox makes of the server's copy of one of the user's sends
/// (its echo), by its client message id ([OutgoingReceipts.matchEcho]).
///
/// | Match | The outbox held | The host |
/// | --- | --- | --- |
/// | [none] | no message by that id (another device's send, or one cancelled or deleted here) | shows the server's message as any other |
/// | [own] | the message, sent, or still on its way (its answer is coming, and a retry under the same client message id is answered with the stored message): its row is the server's message, or becomes it | shows nothing more |
/// | [settled] | the message, failed (its answer was lost, though the server stored it): settled as sent now, its row left the provisional tail | shows the server's message in its place |
///
/// A message on its way is not settled by its echo: the echo and the send's
/// answer race, and settling first would swap the row the user is
/// watching for another instead of letting it turn sent in place.
@immutable
sealed class EchoMatch {
  /// The outgoing [message] was sent, or is on its way; its row is the
  /// echo.
  const factory EchoMatch.own(OutgoingMessage message) = EchoMatch$Own._;

  /// The outgoing [message] had failed and is settled by the echo.
  const factory EchoMatch.settled(OutgoingMessage message) =
      EchoMatch$Settled._;

  const EchoMatch._();

  /// No outgoing message has the echo's client message id.
  static const EchoMatch none = EchoMatch$None._();
}

/// [EchoMatch.none].
final class EchoMatch$None extends EchoMatch {
  const EchoMatch$None._() : super._();

  @override
  String toString() => 'EchoMatch.none';
}

/// [EchoMatch.own].
final class EchoMatch$Own extends EchoMatch {
  const EchoMatch$Own._(this.message) : super._();

  /// The outgoing message, sent.
  final OutgoingMessage message;

  @override
  bool operator ==(Object other) =>
      other is EchoMatch$Own && other.message == message;

  @override
  int get hashCode => message.hashCode;

  @override
  String toString() => 'EchoMatch.own(${message.clientMessageId})';
}

/// [EchoMatch.settled].
final class EchoMatch$Settled extends EchoMatch {
  const EchoMatch$Settled._(this.message) : super._();

  /// The outgoing message as settled: sent, at the echo's id.
  final OutgoingMessage message;

  @override
  bool operator ==(Object other) =>
      other is EchoMatch$Settled && other.message == message;

  @override
  int get hashCode => message.hashCode;

  @override
  String toString() => 'EchoMatch.settled(${message.clientMessageId})';
}

/// The server's receipts of the user's own messages, from account sync:
/// each send's echo (the server stored it) and how far the others have
/// read them (the second check).
///
/// ## Echoes
///
/// A message the user sent comes back in the account's update log with the
/// sending device's client message id. [matchEcho] tells the host whether
/// the outbox holds it ([EchoMatch]): the outbox confirms its own message
/// instead of a duplicate row arriving, and a send that failed though the
/// server stored it (its answer was lost) is settled by the echo, as a
/// restart settles one from fetched history ([ChatOutbox.settleFromHistory]).
///
/// ## Read points
///
/// The others' read mark of the user's messages per chat (the server's
/// read outbox) is [readPointOf]; a message at or below it reads as read
/// ([isRead], the `isRead` of `DeliveryMark.of`). A read point only moves
/// up: the server never takes a read back, and an older update replayed
/// changes nothing.
///
/// ## Following the engine
///
/// [follow] hears every committed write of a `SyncEngine`: each echo is
/// matched (a chat whose host matched it first, while placing its rows,
/// finds it [EchoMatch.own] here and nothing moves twice), each read
/// outbox update and each stored chat summary moves its chat's read point.
final class OutgoingReceipts {
  /// The receipts of [outbox]'s messages.
  OutgoingReceipts(ChatOutbox<Object?> outbox) : _outbox = outbox;

  final ChatOutbox<Object?> _outbox;
  final Map<ChatId, ValueNotifier<int?>> _$readPoints = {};
  bool _$disposed = false;

  /// Matches the echo of the send [clientMessageId] of [chatId], stored by
  /// the server at [serverId]; see [EchoMatch]. Reports `echoMatched`, and
  /// `statusChanged` for a message settled.
  EchoMatch matchEcho(
    ChatId chatId,
    ClientMessageId clientMessageId, {
    required int serverId,
  }) {
    final held = _outbox.byClientMessageId(chatId, clientMessageId);
    return switch (held) {
      null => EchoMatch.none,
      OutgoingMessage(
        status: OutgoingStatus$Sent() ||
            OutgoingStatus$Preparing() ||
            OutgoingStatus$Uploading() ||
            OutgoingStatus$Publishing() ||
            OutgoingStatus$Cancelled(),
      ) =>
        EchoMatch.own(held),
      OutgoingMessage(status: OutgoingStatus$Failed()) => switch (_outbox
          .settleFromHistory(chatId, clientMessageId, serverId: serverId)) {
        final settled? => EchoMatch.settled(settled),
        // Settled between the lookup and now: it is the outbox's own.
        null => EchoMatch.own(held),
      },
    };
  }

  /// The others' read mark of the user's messages in [chatId] (a server
  /// message id), or null before any is known.
  ValueListenable<int?> readPointOf(ChatId chatId) => _point(chatId);

  /// Whether the others have read the user's message at [serverId] of
  /// [chatId].
  bool isRead(ChatId chatId, int serverId) =>
      (_$readPoints[chatId]?.value ?? -1) >= serverId;

  /// Moves [chatId]'s read point up to [maxId]; a lower one changes
  /// nothing. No-op once disposed.
  void moveReadPoint(ChatId chatId, int maxId) {
    if (_$disposed) return;
    final point = _point(chatId);
    if ((point.value ?? -1) >= maxId) return;
    point.value = maxId;
  }

  /// Hears every committed write of [engine] (see the class overview); the
  /// returned function stops it.
  void Function() follow(SyncEngine engine) {
    final stopCommits = engine.followCommits(_heard);
    final stopEchoes = engine.followEchoes(
      (echoes) => echoes.forEach(_matchSync),
    );
    return () {
      stopCommits();
      stopEchoes();
    };
  }

  void _matchSync(SyncEcho echo) {
    if (_$disposed) return;
    matchEcho(
      _chatOf(echo.chat),
      ClientMessageId(echo.clientMessageId),
      serverId: echo.message.id,
    );
  }

  void _heard(SyncCommit commit) {
    for (final summary in commit.chats) {
      if (summary.readOutboxMaxId > 0) {
        moveReadPoint(_chatOf(summary.chat), summary.readOutboxMaxId);
      }
    }
    for (final update in commit.updates) {
      if (update case SyncUpdate$ReadOutbox(:final chat, :final maxId)) {
        moveReadPoint(_chatOf(chat), maxId);
      }
    }
  }

  // The account cache names a chat as the outbox does: one id space, two
  // types for the two seams.
  static ChatId _chatOf(CachedChatId chat) => ChatId(chat.value);

  ValueNotifier<int?> _point(ChatId chatId) =>
      _$readPoints.putIfAbsent(chatId, () => ValueNotifier(null));

  /// Disposes the read points' listenables; later moves are ignored.
  /// Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    for (final point in _$readPoints.values) {
      point.dispose();
    }
    _$readPoints.clear();
  }
}
