import 'dart:async';
import 'dart:typed_data';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/src/diagnostics/outbox_op.dart';
import 'package:chat_outbox/src/diagnostics/outbox_trace.dart';
import 'package:chat_outbox/src/ids/outgoing_id_strategy.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:chat_outbox/src/message/outgoing_message.dart';
import 'package:chat_outbox/src/message/outgoing_payload_codec.dart';
import 'package:chat_outbox/src/message/outgoing_status.dart';
import 'package:chat_outbox/src/outbox/outbox_projection.dart';
import 'package:chat_outbox/src/outbox/publish_rejection_codec.dart';
import 'package:chat_outbox/src/send/outgoing_message_sender.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:meta/meta.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// What the chat publisher counts across its calls, for the outbox's debug
/// snapshot: kept by the outbox, so a sender registered again counts on.
@internal
final class PublishCounters {
  final Map<OutgoingRef, int> _$attempts = {};

  /// Conflicts answered, every chat.
  int conflicts = 0;

  /// Cancels that waited for the sender's answer, which was an accept.
  int cancelsTooLate = 0;

  /// The sender calls for message [clientMessageId] of [chatId] so far.
  int? attemptsOf(ChatId chatId, ClientMessageId clientMessageId) =>
      _$attempts[(chatId, clientMessageId)];

  void _attempted(ChatId chatId, ClientMessageId clientMessageId) =>
      _$attempts.update(
        (chatId, clientMessageId),
        (count) => count + 1,
        ifAbsent: () => 1,
      );
}

/// The publisher `chat.send`: the engine calls it once a message's uploads
/// are done, and it runs the host's sender and turns its answer into the
/// engine's outcome.
///
/// Per call: the sender gets the strategy's proposal, read now, and the
/// message's client message id, the idempotency key of every attempt. The
/// row stays where it sits while the call is out (below the rows of failed
/// messages, which wait above it), so a send that fails moves nothing. A
/// conflict hands the strategy the confirmed messages the sender brought, so
/// the row moves up, and sends again within this call, at most
/// [maxConflicts] times; nothing is uploaded or prepared again. A published
/// answer confirms the row at the server's id, the strategy moving it to
/// `tip+1` above the failed rows (for a replay at another id, after placing
/// what the row missed), and hands the host the message as stored before
/// the engine hears `published`, so the next row's proposal already sits
/// after it.
///
/// The calls of one chat go out one at a time, in the order the engine
/// makes them: the order the messages are ready, so a text sent while an
/// earlier media message uploads goes before it. A message cancelled while
/// it waits for its turn is answered as cancelled and never sent.
///
/// A message the server could not hear (`unreachable`, or a throw) is
/// held by the engine and sent again later; until it is sent, failed or
/// cancelled, the chat's messages ready after it wait here without a call,
/// so a backoff of one message never lets a later one overtake it: the
/// server stores a chat's messages in the order they were ready, also
/// across a lost connection.
@internal
final class ChatSendPublisher<M> implements Publisher {
  /// The publisher over [projection], running [sender].
  ChatSendPublisher({
    required OutboxProjection projection,
    required OutgoingIdStrategy Function(ChatId chatId) strategyOf,
    required OutgoingPayloadCodec<M> codec,
    required OutgoingMessageSender<M> sender,
    required CapabilityFeedback Function(ChatId chatId) feedbackOf,
    required void Function(OutgoingSent<M> sent) onSent,
    required PublishCounters counters,
    required DateTime Function() now,
    required Future<OutgoingMessage?> Function(ClientMessageId clientMessageId)
    restoredMessage,
    void Function(OutgoingMessage message)? onStatusChanged,
  }) : _projection = projection,
       _restoredMessage = restoredMessage,
       _strategyOf = strategyOf,
       _codec = codec,
       _sender = sender,
       _feedbackOf = feedbackOf,
       _onSent = onSent,
       _onStatusChanged = onStatusChanged,
       _counters = counters,
       _now = now;

  /// How many conflicts one publish call answers before it gives up: the
  /// third ends the call as a retryable rejection.
  static const int maxConflicts = 3;

  final OutboxProjection _projection;
  final OutgoingIdStrategy Function(ChatId chatId) _strategyOf;
  final OutgoingPayloadCodec<M> _codec;
  final OutgoingMessageSender<M> _sender;
  final CapabilityFeedback Function(ChatId chatId) _feedbackOf;
  final void Function(OutgoingSent<M> sent) _onSent;
  final void Function(OutgoingMessage message)? _onStatusChanged;
  final PublishCounters _counters;
  final DateTime Function() _now;

  /// The end of each chat's line of sender calls: the call that came last
  /// completes it once its answer is handled.
  final Map<ChatId, Completer<void>> _$lines = {};

  /// The messages of each chat the server could not hear, in the order
  /// they were held: the chat's later messages wait for them.
  final Map<ChatId, List<ClientMessageId>> _$held = {};

  /// Whether message [clientMessageId] of [chatId] waits for a message of
  /// its chat held before it. Messages no longer on their way (sent,
  /// failed, cancelled, gone) leave the hold first.
  bool _behindHeld(ChatId chatId, ClientMessageId clientMessageId) {
    final held = _$held[chatId];
    if (held == null) return false;
    held.removeWhere(
      (other) => switch (_projection.lookup(chatId, other)?.status) {
        null ||
        OutgoingStatus$Sent() ||
        OutgoingStatus$Failed() ||
        OutgoingStatus$Cancelled() => true,
        OutgoingStatus$Preparing() ||
        OutgoingStatus$Uploading() ||
        OutgoingStatus$Publishing() => false,
      },
    );
    if (held.isEmpty) {
      _$held.remove(chatId);
      return false;
    }
    // Not held itself: it was ready after every held one.
    return held.indexOf(clientMessageId) != 0;
  }

  void _hold(ChatId chatId, ClientMessageId clientMessageId) {
    final held = _$held[chatId] ??= [];
    if (!held.contains(clientMessageId)) held.add(clientMessageId);
  }

  void _release(ChatId chatId, ClientMessageId clientMessageId) =>
      _$held[chatId]?.remove(clientMessageId);

  /// The message [clientMessageId] once its chat is restored; null when it
  /// never will be in this run.
  final Future<OutgoingMessage?> Function(ClientMessageId clientMessageId)
  _restoredMessage;

  @override
  Future<PublishOutcome> publish(
    Uint8List payload,
    Map<String, PublishItemRefs> items,
    String idempotencyKey,
  ) => OutboxTrace.publish.runAsync(
    () => _publish(payload, items, ClientMessageId(idempotencyKey)),
  );

  Future<PublishOutcome> _publish(
    Uint8List payload,
    Map<String, PublishItemRefs> items,
    ClientMessageId clientMessageId,
  ) async {
    final started = _now();
    // A job of an earlier run publishes as soon as the sender registers,
    // which may be before the host restores its chat: it waits for the
    // restore, since only then does its message have a row to confirm.
    final message =
        _projection.find(clientMessageId) ??
        await _restoredMessage(clientMessageId);
    if (message == null) {
      // A message this run will not restore (the outbox was disposed, or its
      // payload could not be read and the host gave no row for that).
      // Thrown, the engine fails it as its publisher's error, retryable.
      _report(
        ChatEventLevel.error,
        OutboxOp.senderFailed,
        ChatCorrelation(clientMessageId: clientMessageId),
        {'errorType': 'unknownMessage'},
      );
      throw StateError('No outgoing message $clientMessageId in this run.');
    }
    final chatId = message.chatId;
    // Behind a message of the chat the server could not hear: wait for it
    // to be sent (or to fail, or leave) before going out.
    while (_behindHeld(chatId, clientMessageId)) {
      await _projection.nextChange(chatId);
    }
    // One sender call of a chat at a time, in the order the engine hands the
    // messages over, which is the order they are ready (a text at once, a
    // media message once its uploads are done). Without the line two calls
    // would be out together: the server could store them in either order,
    // and under sequential server ids both would propose the same `tip+1`.
    final ahead = _$lines[chatId]?.future;
    final turn = Completer<void>();
    _$lines[chatId] = turn;
    try {
      if (ahead != null) await ahead;
      // Cancelled while it waited: the job is gone, and nothing is sent.
      final current = _projection.lookup(chatId, clientMessageId);
      if (current == null) {
        return const PublishOutcome.rejected(
          reason: PublishFailureReason.cancelled,
        );
      }
      return await _publishInTurn(
        current,
        payload,
        items,
        started: started,
        waited: ahead != null,
      );
    } finally {
      turn.complete();
      if (identical(_$lines[chatId], turn)) _$lines.remove(chatId);
    }
  }

  Future<PublishOutcome> _publishInTurn(
    OutgoingMessage message,
    Uint8List payload,
    Map<String, PublishItemRefs> items, {
    required DateTime started,
    required bool waited,
  }) async {
    final OutgoingMessage(:chatId, :clientMessageId) = message;
    final strategy = _strategyOf(chatId);
    final jobId = _projection.jobOf(chatId, clientMessageId)?.id;
    final M model;
    try {
      model = _codec.decode(payload);
    } on Object catch (error, stackTrace) {
      _report(
        ChatEventLevel.error,
        OutboxOp.payloadDecodeFailed,
        ChatCorrelation(
          chatId: chatId,
          clientMessageId: clientMessageId,
          jobId: jobId,
        ),
        {'errorType': '${error.runtimeType}', 'payloadBytes': payload.length},
      );
      Error.throwWithStackTrace(error, stackTrace);
    }
    final refs = {
      for (final MapEntry(:key, :value) in items.entries)
        MediaItemId.parse(key): value,
    };
    ChatCorrelation correlation({int? position}) => ChatCorrelation(
      chatId: chatId,
      clientMessageId: clientMessageId,
      jobId: jobId,
      scrollId: switch (position ?? strategy.positionOf(clientMessageId)) {
        final position? => '$position',
        null => null,
      },
    );

    var conflicts = 0;
    for (var attempt = 1; ; attempt++) {
      strategy.sync();
      final proposedId = strategy.proposedId;
      _counters._attempted(chatId, clientMessageId);
      _report(ChatEventLevel.info, OutboxOp.publishAttempt, correlation(), {
        'attempt': attempt,
        'proposedId': ?proposedId,
        'remoteRefs': refs.length,
        if (waited && attempt == 1) 'waitedForTurn': true,
      });
      final OutgoingSendAnswer<M> answer;
      // While the call is out, a cancel waits for its answer: the server
      // may be accepting the message, and an accepted message stays sent.
      _projection.beginSend(chatId, clientMessageId);
      try {
        answer = await _sender.send(
          OutgoingSendRequest(
            chatId: chatId,
            clientMessageId: clientMessageId,
            payload: model,
            items: refs,
            attempt: attempt,
            proposedId: proposedId,
          ),
        );
      } on Object catch (error, stackTrace) {
        // The error may carry the host's message: only its type.
        _report(ChatEventLevel.error, OutboxOp.senderFailed, correlation(), {
          'errorType': '${error.runtimeType}',
        });
        _projection.endSend(chatId, clientMessageId, accepted: false)?.call();
        // Offline the engine holds a throw as unreachable; online it fails
        // the message, which ends the hold.
        _hold(chatId, clientMessageId);
        Error.throwWithStackTrace(error, stackTrace);
      }
      final waiting = _projection.endSend(
        chatId,
        clientMessageId,
        accepted: answer is OutgoingSendResult<M>,
      );
      if (waiting case final cancel?) {
        if (answer case OutgoingSendResult<M>()) {
          _report(ChatEventLevel.info, OutboxOp.cancelTooLate, correlation(), {
            'stage': PublishStage.publish.name,
          });
          _counters.cancelsTooLate++;
          // The job may be gone already (the system's cancel of every job in
          // the transfer envelope took it), and then no completion comes to
          // show the message sent: it is sent from the server's accept.
          if (_projection.lookup(chatId, clientMessageId) case final current?
              when current.status is! OutgoingStatus$Sent) {
            final sent = current.withStatus(const OutgoingStatus.sent());
            _projection.put(sent);
            _report(
              ChatEventLevel.debug,
              OutboxOp.statusChanged,
              correlation(),
              {
                'from': current.status.name,
                'to': const OutgoingStatus.sent().name,
              },
            );
            _onStatusChanged?.call(sent);
          }
        } else {
          // Not accepted: the cancel applies. The job is gone by then, so
          // the engine reads nothing of this answer.
          cancel();
          return const PublishOutcome.rejected(
            reason: PublishFailureReason.cancelled,
          );
        }
      }
      switch (answer) {
        case OutgoingSendAnswer$Unreachable<M>():
          _hold(chatId, clientMessageId);
        case _:
          _release(chatId, clientMessageId);
      }
      switch (answer) {
        case OutgoingSendResult<M>():
          return _published(
            message,
            answer,
            strategy: strategy,
            model: model,
            proposedId: proposedId,
            attempts: attempt,
            started: started,
            jobId: jobId,
          );
        case OutgoingSendAnswer$ReuploadItems<M>(:final itemIds):
          for (final itemId in itemIds) {
            _report(
              ChatEventLevel.warning,
              OutboxOp.reuploadRequested,
              ChatCorrelation(
                chatId: chatId,
                clientMessageId: clientMessageId,
                jobId: jobId,
                mediaItemId: '$itemId',
              ),
              {'items': itemIds.length},
            );
          }
          return PublishOutcome.reuploadItems([
            for (final itemId in itemIds) '$itemId',
          ]);
        case OutgoingSendAnswer$Rejected<M>(:final reason, :final retryable):
          _report(ChatEventLevel.warning, OutboxOp.rejected, correlation(), {
            'reason': 'rejected',
            'retryable': retryable,
          });
          return PublishOutcome.rejected(
            reason: const PublishRejectionCodec().encode(
              OutgoingFailure.rejected(reason),
            ),
            retryable: retryable,
          );
        case OutgoingSendAnswer$Unreachable<M>(:final retryAfter):
          _report(ChatEventLevel.warning, OutboxOp.unreachable, correlation(), {
            'retryAfter': ?retryAfter?.inMilliseconds,
          });
          return PublishOutcome.unreachable(retryAfter: retryAfter);
        case OutgoingSendAnswer$Denied<M>(:final action, :final reason):
          _report(ChatEventLevel.info, OutboxOp.denied, correlation(), {
            'action': action,
            'reason': reason.diagnosticForm,
          });
          _feedbackOf(chatId).onDenied(
            action,
            reason,
            consumer: CapabilityConsumer.outbox,
            correlation: correlation(),
          );
          return PublishOutcome.rejected(
            reason: const PublishRejectionCodec().encode(
              OutgoingFailure.denied(action),
            ),
          );
        case OutgoingSendAnswer$Conflict<M>(:final nextId, :final missing):
          conflicts++;
          _counters.conflicts++;
          _report(
            ChatEventLevel.warning,
            OutboxOp.publishConflict,
            correlation(),
            {
              'attempt': conflicts,
              if (proposedId case final proposed?)
                'distance': nextId - proposed,
            },
          );
          if (conflicts >= maxConflicts) {
            _report(
              ChatEventLevel.error,
              OutboxOp.publishConflictExhausted,
              correlation(),
              {'attempts': attempt},
            );
            return const PublishOutcome.rejected(
              reason: PublishRejectionCodec.conflictCode,
              retryable: true,
            );
          }
          _placeBefore(strategy, missing);
      }
    }
  }

  PublishOutcome _published(
    OutgoingMessage message,
    OutgoingSendResult<M> result, {
    required OutgoingIdStrategy strategy,
    required M model,
    required int? proposedId,
    required int attempts,
    required DateTime started,
    required PublishJobId? jobId,
  }) {
    final OutgoingMessage(:chatId, :clientMessageId) = message;
    // From here a cancel is too late, before the job's completion is seen.
    _projection.accept(chatId, clientMessageId);
    final serverId = result.serverMessageId ?? proposedId;
    // A fetch may have moved the tail while the call was out.
    strategy.sync();
    int? rowAt;
    if (proposedId != null && serverId != null) {
      if (serverId != proposedId) {
        // An idempotent replay: the server has the message at another id.
        _report(
          ChatEventLevel.warning,
          OutboxOp.replayRebased,
          ChatCorrelation(
            chatId: chatId,
            clientMessageId: clientMessageId,
            jobId: jobId,
            scrollId: '$serverId',
          ),
          {'distance': serverId - proposedId},
        );
        if (serverId > proposedId) _placeBefore(strategy, result.missing);
      }
      // The row is confirmed at `tip+1`, the rows still waiting above it
      // (failed messages) passing below it. That is the server's id only
      // while the tail starts there: a peer's message delivered, or a
      // fetch's rows, while the call was out may have moved the tail past
      // it. Confirming the row there would settle the message at an id the
      // server gave another message. The row leaves instead (as for a
      // replay at an id it cannot reach), and the host places the message
      // at the server's id.
      if (strategy.positionOf(clientMessageId) != null &&
          strategy.tip + 1 == serverId) {
        rowAt = strategy.confirm(clientMessageId);
      } else {
        strategy.remove(clientMessageId);
      }
    } else {
      rowAt = strategy.confirm(clientMessageId);
    }
    final position = rowAt ?? serverId ?? message.position;
    if (_projection.lookup(chatId, clientMessageId) case final current?) {
      _projection.put(current.withPosition(position));
    }
    final stored = switch (result.payloadAsStored) {
      final stored? => _codec.encode(stored),
      null => null,
    };
    try {
      _onSent(
        OutgoingSent(
          chatId: chatId,
          clientMessageId: clientMessageId,
          position: position,
          rowAt: rowAt,
          serverMessageId: result.serverMessageId,
          payload: model,
          payloadAsStored: result.payloadAsStored,
          serverKeys: result.serverKeys,
          serverDate: result.serverDate,
        ),
      );
    } on Object catch (error) {
      // The server has the message: a host fault in settling the row must
      // not fail it.
      _report(
        ChatEventLevel.error,
        OutboxOp.senderFailed,
        ChatCorrelation(
          chatId: chatId,
          clientMessageId: clientMessageId,
          jobId: jobId,
        ),
        {'errorType': '${error.runtimeType}', 'in': 'onSent'},
      );
    }
    _report(
      ChatEventLevel.info,
      OutboxOp.published,
      ChatCorrelation(
        chatId: chatId,
        clientMessageId: clientMessageId,
        jobId: jobId,
        scrollId: '$position',
      ),
      {
        'attempts': attempts,
        'durationMs': _now().difference(started).inMilliseconds,
        'serverKeys': result.serverKeys.length,
        'payloadAsStoredDiffers':
            stored != null && !listEquals(stored, message.payload),
      },
    );
    return PublishOutcome.published(
      result: stored,
      serverKeys: {
        for (final MapEntry(:key, :value) in result.serverKeys.entries)
          '$key': value,
      },
    );
  }

  /// Hands [strategy] the confirmed messages a sender brought that land
  /// inside the tail; those the chat holds already (below the tail) are
  /// skipped.
  static void _placeBefore(
    OutgoingIdStrategy strategy,
    List<IChatMessage> missing,
  ) {
    final start = strategy.tip + 1;
    final inside = [
      for (final message in missing)
        if (message.id >= start) message,
    ];
    if (inside.isNotEmpty) strategy.incoming(inside);
  }

  static void _report(
    ChatEventLevel level,
    OutboxOp op,
    ChatCorrelation correlation,
    Map<String, Object> fields,
  ) => ChatDiagnostics.current.emit(
    level,
    ChatEventCategory.outbox,
    op,
    correlation: correlation,
    fields: () => fields,
  );
}
