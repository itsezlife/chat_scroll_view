import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:chat_outbox/src/diagnostics/outbox_op.dart';
import 'package:chat_outbox/src/edits/outgoing_edit_sender.dart';
import 'package:chat_outbox/src/edits/pending_action_record.dart';
import 'package:chat_outbox/src/edits/pending_edit.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:chat_outbox/src/message/outgoing_payload_codec.dart';
import 'package:chat_outbox/src/transfers/outbox_transfers.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// The user's edits of messages until the server confirms them: each one a
/// **pending action**, shown at once by the host, kept in a publish job of
/// its own and sent when the network allows, in the order the user made
/// them.
///
/// Made by `ChatOutbox.edits`, which shares its transfer engine and its
/// view of the messages on their way.
///
/// | The message | Trigger | Effect |
/// | --- | --- | --- |
/// | not heard of by the server (its send has made no call yet) | [edit] | the send carries the edit (`ChatOutbox.rewrite`): [PendingEditOutcome.folded], nothing pending |
/// | sent, or on its way after a call | [edit] | a pending edit, its base the version the host passes: [PendingEditOutcome.queued]; one of a message still on its way waits for its send |
/// | an edit queued (no call out) | [edit] | latest wins: the queued one never goes out, the new one keeps its base: [PendingEditOutcome.replaced] |
/// | an edit's call out | [edit] | queued behind it; the base becomes that edit's content if the server applies it |
/// | an edit pending | the server applies it | `EditSettlement.applied` |
/// | an edit pending | no network, a timeout, a 5xx, a rate limit | still pending; sent again with the same key once online, or after the backoff |
/// | an edit pending | the server refuses it | `EditSettlement.rejected`: back to the base; the host tells the user |
/// | an edit pending, no call out | [cancel] | `EditSettlement.cancelled` at once: back to the base |
/// | an edit's call out | [cancel] | [PendingEditCancelOutcome.pending]: `cancelled` on any answer but an apply, `applied` on an apply |
/// | an edit pending | a restart | [pendingFor] reads it back and it goes on, base and all |
/// | an edit of the user's message pending | the message is cancelled or deleted before the server had it | `EditSettlement.dropped` |
///
/// The edits of one message publish one after another (an ordering group
/// per message), so the server applies them in the order made; edits of
/// different messages do not wait for each other. A held edit keeps its
/// place: nothing behind it overtakes it.
///
/// Each pending edit's job carries a [PendingActionRecord] (kind `edit`):
/// the record names the chat, the target, the edit's key and the host's
/// bytes of the edit and of its base, so a restart restores and reverts it
/// with no store beside the journal. The journal is the engine's: never a
/// cache, never dropped.
final class ChatEdits<E> {
  /// Edits over [transfers]; see `ChatOutbox.edits`.
  @internal
  ChatEdits.internal({
    required OutboxTransfers transfers,
    required OutgoingPayloadCodec<E> codec,
    required void Function(EditSettlement<E> settlement) onSettled,
    required bool Function(ChatId chatId, ClientMessageId id, E edit) rewrite,
    required Future<bool> Function(ChatId chatId, ClientMessageId id) sendOf,
    EditId Function()? editIds,
  }) : _transfers = transfers,
       _codec = codec,
       _onSettled = onSettled,
       _rewrite = rewrite,
       _sendOf = sendOf,
       _issueEditId = editIds ?? _$randomEditId;

  /// The publisher id the edits' jobs name: the host's edit sender,
  /// registered through [registerSender].
  static const String publisherId = 'chat.edit';

  /// The tag prefix of every pending action job of [chatId].
  static String tagPrefixOf(ChatId chatId) => 'chat.action:$chatId:';

  /// The ordering group of [chatId]'s actions on [target]: one line per
  /// message.
  static String groupOf(ChatId chatId, EditTarget target) =>
      '${tagPrefixOf(chatId)}${target.key}';

  final OutboxTransfers _transfers;
  final OutgoingPayloadCodec<E> _codec;
  final void Function(EditSettlement<E> settlement) _onSettled;
  final bool Function(ChatId chatId, ClientMessageId id, E edit) _rewrite;
  final Future<bool> Function(ChatId chatId, ClientMessageId id) _sendOf;
  final EditId Function() _issueEditId;

  /// The newest edit of each message, by chat and target key.
  final Map<(ChatId, String), _Entry<E>> _$latest = {};

  /// Every edit this run knows that has not settled, the newest and the
  /// ones whose call is out behind it, by edit id.
  final Map<EditId, _Entry<E>> _$entries = {};

  /// Each chat's restore, run once.
  final Map<ChatId, Future<List<PendingEdit<E>>>> _$restores = {};
  final Set<ChatId> _$restoredChats = {};
  final Map<ChatId, Completer<void>> _$restoreWaiters = {};

  /// The chats whose jobs are watched.
  final Map<ChatId, StreamSubscription<List<PublishJobSnapshot>>> _$watches =
      {};

  bool _$disposed = false;

  // --- Editing ---------------------------------------------------------------

  /// Edits [target] of [chatId] into [edit]; [base] is the message as the
  /// server holds it now (the host's row before the change). The host shows
  /// [edit] at once with the "edited" mark and the clock while
  /// [isPending]; see the class table for what happens next.
  PendingEditOutcome edit(
    ChatId chatId,
    EditTarget target, {
    required E edit,
    required E base,
  }) {
    _checkNotDisposed();
    final key = (chatId, target.key);
    final current = _$latest[key];
    if (current == null) {
      if (target case EditTarget$Outgoing(
        :final clientMessageId,
      ) when _rewrite(chatId, clientMessageId, edit)) {
        return PendingEditOutcome.folded;
      }
    }
    var replaced = false;
    if (current != null && !current.inCall) {
      _transfers.cancel(current.job);
      _$entries.remove(current.pending.id);
      replaced = true;
    }
    final pending = PendingEdit<E>(
      chatId: chatId,
      target: target,
      id: _issueEditId(),
      edit: edit,
      base: current?.pending.base ?? base,
    );
    final entry = _queue(pending);
    _$latest[key] = entry;
    _watch(chatId);
    _report(ChatEventLevel.info, OutboxOp.editQueued, entry, {
      'replaced': replaced,
      'behindCall': current?.inCall ?? false,
    });
    return replaced ? PendingEditOutcome.replaced : PendingEditOutcome.queued;
  }

  _Entry<E> _queue(PendingEdit<E> pending) {
    final payload = const PendingActionRecordCodec().encode(
      PendingActionRecord(
        kind: PendingActionKind.edit,
        chatId: pending.chatId,
        target: pending.target.key,
        id: pending.id,
        payload: _codec.encode(pending.edit),
        base: _codec.encode(pending.base),
      ),
    );
    final job = _transfers.publish(
      PublishRequest(
        items: const [],
        payload: payload,
        publisher: publisherId,
        tag: '${tagPrefixOf(pending.chatId)}${pending.id}',
        orderingGroup: groupOf(pending.chatId, pending.target),
        idempotencyKey: pending.id,
      ),
    );
    return _$entries[pending.id] = _Entry(pending, job);
  }

  /// Whether an edit of [target] of [chatId] is pending: the host's clock.
  bool isPending(ChatId chatId, EditTarget target) =>
      _$latest.containsKey((chatId, target.key));

  /// The newest pending edit of [target] of [chatId], or null.
  PendingEdit<E>? pendingOf(ChatId chatId, EditTarget target) =>
      _$latest[(chatId, target.key)]?.pending;

  /// The newest pending edit of each message of [chatId] this run knows
  /// (after [pendingFor] for an earlier run's): what the host shows over
  /// rows it loads again, a refetch having brought the server's version.
  List<PendingEdit<E>> pendingIn(ChatId chatId) => [
    for (final MapEntry(key: (chat, _), :value) in _$latest.entries)
      if (chat == chatId) value.pending,
  ];

  /// Cancels the pending edit of [target] of [chatId] (the message menu's
  /// Cancel editing): the message goes back to the version the server
  /// holds. See [PendingEditCancelOutcome]; guarded against a burst, since a
  /// repeat finds nothing pending.
  PendingEditCancelOutcome cancel(ChatId chatId, EditTarget target) {
    _checkNotDisposed();
    final key = (chatId, target.key);
    final latest = _$latest[key];
    if (latest == null) return PendingEditCancelOutcome.none;
    final inCall = [
      for (final entry in _$entries.values)
        if (entry.pending.chatId == chatId &&
            entry.pending.target == target &&
            entry.inCall)
          entry,
    ];
    if (!latest.inCall) {
      _transfers.cancel(latest.job);
      _$entries.remove(latest.pending.id);
    }
    if (inCall.isEmpty) {
      _$latest.remove(key);
      _report(ChatEventLevel.info, OutboxOp.editCancelled, latest, {
        'waits': false,
      });
      _onSettled(EditSettlement.cancelled(latest.pending));
      return PendingEditCancelOutcome.cancelled;
    }
    // The call's answer decides: the message shows the cancelled edit's
    // base unless the server applied the edit in the call.
    final waiting = inCall.last
      ..cancelRequested = true
      ..pending = inCall.last.pending.withBase(latest.pending.base);
    _$latest[key] = waiting;
    _report(ChatEventLevel.info, OutboxOp.editCancelled, latest, {
      'waits': true,
    });
    return PendingEditCancelOutcome.pending;
  }

  // --- Publishing ------------------------------------------------------------

  /// Registers the host's [sender] as the publisher of every pending edit,
  /// replacing any registered before. The host's duty: once at start.
  /// Until then every edit waits, after a restart too.
  void registerSender(OutgoingEditSender<E> sender) {
    _checkNotDisposed();
    _transfers.registerPublisher(publisherId, _EditPublisher(this, sender));
  }

  Future<PublishOutcome> _publish(
    OutgoingEditSender<E> sender,
    Uint8List payload,
  ) async {
    final PendingActionRecord record;
    try {
      record = const PendingActionRecordCodec().decode(payload);
    } on FormatException catch (error) {
      _reportUnreadable(null, error);
      rethrow;
    }
    final id = EditId(record.id);
    if (!_$entries.containsKey(id)) await _restoredChat(record.chatId);
    final entry = _$entries[id];
    // Cancelled, or replaced, in an earlier run or this one: nothing goes.
    if (entry == null || _$disposed) {
      return const PublishOutcome.rejected(
        reason: PublishFailureReason.cancelled,
      );
    }
    final pending = entry.pending;
    var waitedForSend = false;
    if (pending.target case EditTarget$Outgoing(:final clientMessageId)) {
      waitedForSend = true;
      if (!await _sendOf(pending.chatId, clientMessageId)) {
        if (_$entries[id] case final current?) _drop(current);
        return const PublishOutcome.rejected(reason: _goneCode);
      }
    }
    // Cancelled or replaced while it waited for its send.
    if (!identical(_$entries[id], entry)) {
      return const PublishOutcome.rejected(
        reason: PublishFailureReason.cancelled,
      );
    }
    _report(ChatEventLevel.debug, OutboxOp.editAttempt, entry, {
      'waitedForSend': waitedForSend,
    });
    final OutgoingEditAnswer answer;
    entry.inCall = true;
    try {
      answer = await sender.send(
        OutgoingEditRequest(
          chatId: pending.chatId,
          target: pending.target,
          id: pending.id,
          edit: pending.edit,
        ),
      );
    } on Object {
      entry.inCall = false;
      // The error may carry the host's content: only its type.
      if (entry.cancelRequested) {
        _cancelled(entry);
        return const PublishOutcome.rejected(
          reason: PublishFailureReason.cancelled,
        );
      }
      // Offline the engine holds the job; online it fails it, and the
      // watch settles it as refused.
      rethrow;
    }
    entry.inCall = false;
    switch (answer) {
      case OutgoingEditAnswer$Applied():
        _applied(entry);
        return PublishOutcome.published();
      case OutgoingEditAnswer$Rejected(:final code):
        if (entry.cancelRequested) {
          _cancelled(entry);
        } else {
          _rejected(entry, code);
        }
        return const PublishOutcome.rejected(reason: _rejectedCode);
      case OutgoingEditAnswer$Unreachable(:final retryAfter):
        if (entry.cancelRequested) {
          _cancelled(entry);
          return const PublishOutcome.rejected(
            reason: PublishFailureReason.cancelled,
          );
        }
        _report(ChatEventLevel.warning, OutboxOp.editUnreachable, entry, {
          'retryAfter': ?retryAfter?.inMilliseconds,
        });
        return PublishOutcome.unreachable(retryAfter: retryAfter);
    }
  }

  /// The rejection code an edit's job ends with when the server refused it
  /// (the sender's own code goes to the host, never into the journal).
  static const String _rejectedCode = 'chat.edit.rejected';

  /// The rejection code an edit's job ends with when its message is gone.
  static const String _goneCode = 'chat.edit.gone';

  // --- Settling --------------------------------------------------------------

  /// Takes [entry] out; answers whether it was the newest of its message.
  bool _remove(_Entry<E> entry) {
    _$entries.remove(entry.pending.id);
    final key = (entry.pending.chatId, entry.pending.target.key);
    if (identical(_$latest[key], entry)) {
      _$latest.remove(key);
      return true;
    }
    return false;
  }

  void _applied(_Entry<E> entry) {
    final key = (entry.pending.chatId, entry.pending.target.key);
    final newest = _remove(entry);
    _report(ChatEventLevel.info, OutboxOp.editApplied, entry, {
      'superseded': !newest,
    });
    if (newest) {
      if (entry.cancelRequested) {
        _report(ChatEventLevel.info, OutboxOp.editDropped, entry, {
          'reason': 'tooLate',
        });
      }
      _onSettled(EditSettlement.applied(entry.pending));
      return;
    }
    // A later edit is pending: the server now holds this one, which that
    // edit goes back to if it is refused.
    if (_$latest[key] case final later?) {
      later.pending = later.pending.withBase(entry.pending.edit);
    }
  }

  void _rejected(_Entry<E> entry, String code) {
    final newest = _remove(entry);
    _report(ChatEventLevel.warning, OutboxOp.editRejected, entry, {
      'superseded': !newest,
    });
    if (newest) _onSettled(EditSettlement.rejected(entry.pending, code));
  }

  void _cancelled(_Entry<E> entry) {
    final key = (entry.pending.chatId, entry.pending.target.key);
    final base = _$latest[key]?.pending.base ?? entry.pending.base;
    if (_remove(entry)) {
      _onSettled(EditSettlement.cancelled(entry.pending.withBase(base)));
    }
  }

  void _drop(_Entry<E> entry) {
    final newest = _remove(entry);
    _report(ChatEventLevel.info, OutboxOp.editDropped, entry, {
      'reason': 'messageGone',
    });
    if (newest) _onSettled(EditSettlement.dropped(entry.pending));
  }

  // --- Restart and the jobs' end ---------------------------------------------

  /// The pending edits of [chatId], newest per message: after a restart,
  /// read back from their jobs, so the host shows each one again over the
  /// message (with the clock). The first call per chat restores; later
  /// calls answer the edits as they are now.
  ///
  /// An edit's job that already ended is not pending: a refused one (the
  /// app went before it was cleared) is cleared now, with no settlement:
  /// the message the host reads from the server is the base. A record
  /// that does not decode is reported (`editRecordUnreadable`) and its job
  /// left alone. Reports `editsRestored`.
  Future<List<PendingEdit<E>>> pendingFor(ChatId chatId) {
    _checkNotDisposed();
    return _$restores[chatId] ??= _restore(chatId);
  }

  Future<List<PendingEdit<E>>> _restore(ChatId chatId) async {
    final jobs = await _transfers
        .watchJobs(
          PublishJobFilter(
            tagPrefix: tagPrefixOf(chatId),
            publisher: publisherId,
          ),
        )
        .first;
    var settled = 0;
    for (final job in [...jobs]..sort(_byCreation)) {
      switch (job.state) {
        case PublishJobState$Completed():
          continue;
        case PublishJobState$Failed():
          settled++;
          _transfers.cancel(job.id);
          continue;
        case _:
          break;
      }
      final pending = _pendingOf(chatId, job);
      if (pending == null || _$entries.containsKey(pending.id)) continue;
      final entry = _$entries[pending.id] = _Entry(pending, job.id);
      // Created in order: the last one of a message is its newest.
      _$latest[(chatId, pending.target.key)] = entry;
    }
    _$restoredChats.add(chatId);
    _$restoreWaiters.remove(chatId)?.complete();
    _watch(chatId);
    final restored = [
      for (final MapEntry(key: (chat, _), :value) in _$latest.entries)
        if (chat == chatId) value.pending,
    ];
    ChatDiagnostics.current.emit(
      ChatEventLevel.info,
      ChatEventCategory.outbox,
      OutboxOp.editsRestored,
      correlation: ChatCorrelation(chatId: chatId),
      fields: () => {'pending': restored.length, 'settled': settled},
    );
    return restored;
  }

  PendingEdit<E>? _pendingOf(ChatId chatId, PublishJobSnapshot job) {
    final payload = _transfers.payloadOf(job.id);
    if (payload == null) return null;
    try {
      final record = const PendingActionRecordCodec().decode(payload);
      if (record.kind != PendingActionKind.edit || record.chatId != chatId) {
        return null;
      }
      final base = record.base;
      if (base == null) {
        throw const FormatException('An edit record needs a "base"');
      }
      return PendingEdit(
        chatId: chatId,
        target: EditTarget.parse(record.target),
        id: EditId(record.id),
        edit: _codec.decode(record.payload),
        base: _codec.decode(base),
      );
    } on FormatException catch (error) {
      _reportUnreadable(job.id, error, chatId: chatId);
      return null;
    }
  }

  Future<void> _restoredChat(ChatId chatId) {
    if (_$disposed || _$restoredChats.contains(chatId)) return Future.value();
    return (_$restoreWaiters[chatId] ??= Completer<void>()).future;
  }

  static int _byCreation(PublishJobSnapshot a, PublishJobSnapshot b) =>
      a.createdAt.compareTo(b.createdAt);

  /// Follows [chatId]'s edit jobs: one that failed is cleared from the
  /// journal, and settled as refused when it had not been (the sender
  /// threw while online).
  void _watch(ChatId chatId) {
    if (_$watches.containsKey(chatId)) return;
    _$watches[chatId] = _transfers
        .watchJobs(
          PublishJobFilter(
            tagPrefix: tagPrefixOf(chatId),
            publisher: publisherId,
          ),
        )
        .listen(_ended);
  }

  void _ended(List<PublishJobSnapshot> jobs) {
    if (_$disposed) return;
    for (final job in jobs) {
      if (job.state case PublishJobState$Failed(:final reason)) {
        final entry = _$entries.values
            .where((entry) => entry.job == job.id)
            .firstOrNull;
        if (entry != null && !entry.inCall) {
          if (entry.cancelRequested) {
            _cancelled(entry);
          } else {
            _rejected(entry, '$reason');
          }
        }
        _transfers.cancel(job.id);
      }
    }
  }

  // --- Lifecycle ---------------------------------------------------------------

  /// Stops watching the jobs; they stay in the engine's journal and go on
  /// in the next run. Idempotent.
  Future<void> dispose() async {
    if (_$disposed) return;
    _$disposed = true;
    for (final waiter in _$restoreWaiters.values) {
      waiter.complete();
    }
    _$restoreWaiters.clear();
    final watches = [..._$watches.values];
    _$watches.clear();
    await Future.wait([for (final watch in watches) watch.cancel()]);
  }

  void _checkNotDisposed() {
    if (_$disposed) throw StateError('The edits were disposed.');
  }

  static void _report(
    ChatEventLevel level,
    OutboxOp op,
    _Entry<Object?> entry,
    Map<String, Object> fields,
  ) {
    final pending = entry.pending;
    ChatDiagnostics.current.emit(
      level,
      ChatEventCategory.outbox,
      op,
      correlation: ChatCorrelation(
        chatId: pending.chatId,
        clientMessageId: switch (pending.target) {
          EditTarget$Outgoing(:final clientMessageId) => clientMessageId,
          EditTarget$Sent() => null,
        },
        jobId: entry.job,
      ),
      fields: () => {
        'target': pending.target.kind,
        if (pending.target case EditTarget$Sent(:final serverMessageId))
          'serverMessageId': serverMessageId,
        ...fields,
      },
    );
  }

  static void _reportUnreadable(
    PublishJobId? job,
    FormatException error, {
    ChatId? chatId,
  }) => ChatDiagnostics.current.emit(
    ChatEventLevel.error,
    ChatEventCategory.outbox,
    OutboxOp.editRecordUnreadable,
    correlation: ChatCorrelation(chatId: chatId, jobId: job),
    fields: () => {'errorType': '${error.runtimeType}'},
  );

  static final Random _$random = Random.secure();

  static EditId _$randomEditId() => EditId(
    [
      for (var i = 0; i < 16; i++)
        _$random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join(),
  );
}

/// One edit this run knows, with its job and its call's state.
final class _Entry<E> {
  _Entry(this.pending, this.job);

  /// The edit; its base moves when an earlier edit of its message is
  /// applied, or a cancel waits on this one.
  PendingEdit<E> pending;
  final PublishJobId job;

  /// Whether its sender call is out.
  bool inCall = false;

  /// Whether the user cancelled it while its call was out.
  bool cancelRequested = false;
}

/// The engine's view of the edits: one publisher for every chat.
final class _EditPublisher<E> implements Publisher {
  _EditPublisher(this._edits, this._sender);

  final ChatEdits<E> _edits;
  final OutgoingEditSender<E> _sender;

  @override
  Future<PublishOutcome> publish(
    Uint8List payload,
    Map<String, PublishItemRefs> items,
    String idempotencyKey,
  ) => _edits._publish(_sender, payload);
}
