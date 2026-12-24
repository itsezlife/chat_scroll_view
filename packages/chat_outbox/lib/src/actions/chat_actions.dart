import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:chat_outbox/src/actions/chat_action.dart';
import 'package:chat_outbox/src/actions/chat_action_policy.dart';
import 'package:chat_outbox/src/actions/chat_action_sender.dart';
import 'package:chat_outbox/src/diagnostics/outbox_op.dart';
import 'package:chat_outbox/src/edits/chat_edits.dart';
import 'package:chat_outbox/src/edits/pending_action_record.dart';
import 'package:chat_outbox/src/edits/pending_edit.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:chat_outbox/src/transfers/outbox_transfers.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// The action log: the user's small changes to chats and messages (a
/// delete, a read mark, reactions, mute, archive, a pinned chat, a draft,
/// a cleared history) until the server confirms them. The host applies
/// each one locally at once; the log keeps it in a publish job of its own
/// beside the sends and the edits, and sends it when the network allows.
///
/// Made by `ChatOutbox.actions`, which shares its transfer engine and its
/// view of the messages on their way. Each kind follows its rule
/// ([ChatActionPolicy]).
///
/// | Kind | Trigger | Effect |
/// | --- | --- | --- |
/// | any | [put], nothing pending of its kind and target | queued ([ActionPut.queued]); a kind with a delay (read mark, draft) is held that long first |
/// | any | [put], one queued (no call out) | latest wins ([ActionPut.replaced]): the queued one never goes out, its base stays |
/// | any | [put], one in its server call | queued behind it ([ActionPut.behind]); once that one is applied it is the new one's base |
/// | read mark | [put] not above the pending one | [ActionPut.ignored] |
/// | read reactions | [put], one queued | [ActionPut.replaced]: one call with the messages of both |
/// | read reactions | [put] naming no message the pending one lacks | [ActionPut.ignored] |
/// | read all reactions | [put] while read reactions of the chat are queued | those are `ActionSettlement.dropped` |
/// | delete | [put] while other actions on its message are queued | those are `ActionSettlement.dropped` |
/// | delete chat | [put] while other chat-level actions of the chat are queued | those are `ActionSettlement.dropped` |
/// | any | the server applies it | `ActionSettlement.applied` |
/// | any | no network, a timeout, a 5xx, a rate limit | still pending; sent again with the same key once online, or after the backoff |
/// | delete, read mark, reactions read, chat state, the chat list's commands | the server refuses it | `ActionSettlement.rejected`, no revert: dropped silently |
/// | reaction | the server refuses it | `ActionSettlement.rejected` with revert: back to its base |
/// | any | a restart | [pendingFor] reads it back and it goes on, with its key |
/// | held (delayed) | [flush], [dispose] | journaled at once |
/// | on the user's message still on its way | its send lands | sent after it |
/// | on the user's message still on its way | its send is cancelled | `ActionSettlement.dropped`, no call |
///
/// The actions of one kind and target publish one after another; the
/// actions on one message share its line with its edits
/// (`ChatEdits.groupOf`), so a delete waits for an edit's call before it.
/// A delete of a message still on its way is not an action: the host
/// cancels its send (`ChatOutbox.delete`), which reaches no server.
///
/// Each job carries a [PendingActionRecord] (kinds other than `edit`, each
/// at the record version that added it) naming the chat, the target, the action's key and its bytes
/// and its base's, so a restart restores it with no store beside the
/// journal. The journal is the engine's: never a cache, never dropped.
final class ChatActions {
  /// The log over [transfers]; see `ChatOutbox.actions`.
  @internal
  ChatActions.internal({
    required OutboxTransfers transfers,
    required void Function(ActionSettlement settlement) onSettled,
    required Future<bool> Function(ChatId chatId, ClientMessageId id) sendOf,
    ChatActionPolicy policy = const ChatActionPolicy(),
    ActionId Function()? actionIds,
  }) : _transfers = transfers,
       _onSettled = onSettled,
       _sendOf = sendOf,
       _policy = policy,
       _issueId = actionIds ?? _$randomId;

  /// The publisher id the actions' jobs name: the host's action sender,
  /// registered through [registerSender].
  static const String publisherId = 'chat.action';

  /// The ordering group of [chatId]'s actions on [target]: a message's is
  /// the line its edits take (`ChatEdits.groupOf`).
  static String groupOf(ChatId chatId, ActionTarget target) =>
      '${ChatEdits.tagPrefixOf(chatId)}${target.key}';

  final OutboxTransfers _transfers;
  final void Function(ActionSettlement settlement) _onSettled;
  final Future<bool> Function(ChatId chatId, ClientMessageId id) _sendOf;
  final ChatActionPolicy _policy;
  final ActionId Function() _issueId;

  /// The newest action of each kind and target, by chat, kind and target
  /// key.
  final Map<_Key, _Entry> _$latest = {};

  /// Every action this run knows that has not settled, the newest and the
  /// ones whose call is out behind it, by action id.
  final Map<ActionId, _Entry> _$entries = {};

  final Map<ChatId, Future<List<PendingAction>>> _$restores = {};
  final Set<ChatId> _$restoredChats = {};
  final Map<ChatId, Completer<void>> _$restoreWaiters = {};
  final Map<ChatId, StreamSubscription<List<PublishJobSnapshot>>> _$watches =
      {};

  bool _$disposed = false;

  // --- Putting ---------------------------------------------------------------

  /// Puts [action] of [chatId] in the log; the host has applied it locally
  /// already. [base] is what the target shows again on a refusal, for a
  /// kind that reverts (a reaction: the set before); the base of the first
  /// pending action of a kind and target stays through every one that
  /// replaces it. See the class table for what happens next.
  ActionPut put(ChatId chatId, ChatAction action, {ChatAction? base}) {
    _checkNotDisposed();
    switch (action) {
      // A delete takes the place of every other action on its message.
      case ChatAction$Delete(:final target):
        _dropQueued(
          chatId,
          (other) => other.target == target && other.kind != action.kind,
          reason: 'deleted',
        );
      // A deleted chat's other chat-level actions are moot. Actions on its
      // messages stay (a delete for everyone still matters to the other
      // members).
      case ChatAction$DeleteChat(:final target):
        _dropQueued(
          chatId,
          (other) => other.target == target && other.kind != action.kind,
          reason: 'chatDeleted',
        );
      case ChatAction$ReadAllReactions():
        _dropQueued(
          chatId,
          (other) => other.kind == PendingActionKind.readReactions,
          reason: 'allReactionsRead',
        );
      case _:
        break;
    }
    final key = _keyOf(chatId, action.kind, action.target);
    final current = _$latest[key];
    final effect = _policy.put(
      action,
      newest: current?.pending.action,
      newestInCall: current?.inCall ?? false,
    );
    var next = action;
    _Hold? hold;
    switch (effect) {
      case ActionPut.ignored:
        return effect;
      case ActionPut.replaced:
        next = _policy.replacing(action, current!.pending.action);
        hold = current.hold;
        current.hold = null;
        if (current.job case final job?) _transfers.cancel(job);
        _$entries.remove(current.pending.id);
      case ActionPut.queued || ActionPut.behind:
        break;
    }
    final entry = _Entry(
      PendingAction(
        chatId: chatId,
        id: _issueId(),
        action: next,
        base: current?.pending.base ?? base,
      ),
    );
    _$entries[entry.pending.id] = entry;
    _$latest[key] = entry;
    _watch(chatId);
    final delay = _policy.ruleOf(action.kind).delay;
    switch ((hold, delay)) {
      case (final _Hold hold?, _):
        // The window started with the first of the burst.
        entry.hold = hold..entry = entry;
      case (null, Duration.zero):
        _journal(entry);
      case (null, final delay) when current == null || current.inCall:
        final hold = entry.hold = _Hold(entry);
        hold.timer = Timer(delay, () => _journal(hold.entry));
      case (null, _):
        // A queued one waited its window: the new one goes now.
        _journal(entry);
    }
    _report(ChatEventLevel.info, OutboxOp.actionQueued, entry, {
      'put': effect.name,
      'held': entry.job == null,
    });
    return effect;
  }

  // Drops the actions of [chatId] that [moot] picks and that have no call
  // out: none of them reaches the server.
  void _dropQueued(
    ChatId chatId,
    bool Function(ChatAction action) moot, {
    required String reason,
  }) {
    for (final entry in [..._$entries.values]) {
      final pending = entry.pending;
      if (pending.chatId != chatId || entry.inCall || !moot(pending.action)) {
        continue;
      }
      entry.hold?.timer?.cancel();
      entry.hold = null;
      if (entry.job case final job?) _transfers.cancel(job);
      _drop(entry, reason);
    }
  }

  void _journal(_Entry entry) {
    entry.hold?.timer?.cancel();
    entry.hold = null;
    if (entry.job != null || !identical(_$entries[entry.pending.id], entry)) {
      return;
    }
    final pending = entry.pending;
    final action = pending.action;
    entry.job = _transfers.publish(
      PublishRequest(
        items: const [],
        payload: const PendingActionRecordCodec().encode(
          PendingActionRecord(
            kind: action.kind,
            chatId: pending.chatId,
            target: action.target.key,
            id: pending.id,
            payload: action.payload,
            base: pending.base?.payload,
          ),
        ),
        publisher: publisherId,
        tag: '${ChatEdits.tagPrefixOf(pending.chatId)}${pending.id}',
        orderingGroup: groupOf(pending.chatId, action.target),
        idempotencyKey: pending.id,
      ),
    );
  }

  /// Journals every held action of [chatId] (every chat's when null) now,
  /// its delay cut short: the host's call when the user leaves the chat or
  /// the app goes to the background.
  void flush([ChatId? chatId]) {
    _checkNotDisposed();
    _flush(chatId);
  }

  void _flush(ChatId? chatId) {
    for (final entry in [..._$entries.values]) {
      if (entry.job == null &&
          (chatId == null || entry.pending.chatId == chatId)) {
        _journal(entry);
      }
    }
  }

  /// Whether an action of [kind] on [target] of [chatId] is pending.
  bool isPending(ChatId chatId, PendingActionKind kind, ActionTarget target) =>
      _$latest.containsKey(_keyOf(chatId, kind, target));

  /// The newest pending action of [kind] on [target] of [chatId], or null.
  PendingAction? pendingOf(
    ChatId chatId,
    PendingActionKind kind,
    ActionTarget target,
  ) => _$latest[_keyOf(chatId, kind, target)]?.pending;

  /// The newest pending action of each kind and target of [chatId] this
  /// run knows (after [pendingFor] for an earlier run's): what the host
  /// applies again over rows it loads (a deleted message hidden again).
  List<PendingAction> pendingIn(ChatId chatId) => [
    for (final MapEntry(key: (chat, _, _), :value) in _$latest.entries)
      if (chat == chatId) value.pending,
  ];

  /// The highest read mark of [chatId] not confirmed yet, held or sent:
  /// what the chat counts as read over the server's older mark. Null for
  /// none.
  int? readMarkOf(ChatId chatId) {
    int? highest;
    for (final entry in _$entries.values) {
      if (entry.pending case PendingAction(
        chatId: final chat,
        action: ChatAction$ReadMark(:final upTo),
      ) when chat == chatId && upTo > (highest ?? upTo - 1)) {
        highest = upTo;
      }
    }
    return highest;
  }

  /// The reads of [chatId]'s reactions not confirmed yet, of every call:
  /// [pendingOf] answers the newest alone, and one may be out before it.
  PendingReactionReads reactionReadsOf(ChatId chatId) {
    final messages = <int>{};
    var all = false;
    for (final _Entry(:pending) in _$entries.values) {
      if (pending.chatId != chatId) continue;
      switch (pending.action) {
        case ChatAction$ReadReactions(messages: final read):
          messages.addAll(read);
        case ChatAction$ReadAllReactions():
          all = true;
        case _:
          break;
      }
    }
    return PendingReactionReads(messages: messages, all: all);
  }

  // --- Publishing ------------------------------------------------------------

  /// Registers the host's [sender] as the publisher of every pending
  /// action, replacing any registered before. The host's duty: once at
  /// start. Until then every action waits, after a restart too.
  void registerSender(ChatActionSender sender) {
    _checkNotDisposed();
    _transfers.registerPublisher(publisherId, _ActionPublisher(this, sender));
  }

  Future<PublishOutcome> _publish(
    ChatActionSender sender,
    Uint8List payload,
  ) async {
    final PendingActionRecord record;
    try {
      record = const PendingActionRecordCodec().decode(payload);
    } on FormatException catch (error) {
      _reportUnreadable(null, error);
      rethrow;
    }
    final id = ActionId(record.id);
    if (!_$entries.containsKey(id)) await _restoredChat(record.chatId);
    final entry = _$entries[id];
    if (entry == null || _$disposed) {
      return const PublishOutcome.rejected(
        reason: PublishFailureReason.cancelled,
      );
    }
    final pending = entry.pending;
    var waitedForSend = false;
    if ((pending.action.target, _policy.ruleOf(pending.action.kind)) case (
      ActionTarget$Message(
        message: EditTarget$Outgoing(:final clientMessageId),
      ),
      ChatActionRule(waitsForSend: true),
    )) {
      waitedForSend = true;
      if (!await _sendOf(pending.chatId, clientMessageId)) {
        if (_$entries[id] case final current?) _drop(current, 'messageGone');
        return const PublishOutcome.rejected(reason: _goneCode);
      }
    }
    if (!identical(_$entries[id], entry)) {
      return const PublishOutcome.rejected(
        reason: PublishFailureReason.cancelled,
      );
    }
    _report(ChatEventLevel.debug, OutboxOp.actionAttempt, entry, {
      'waitedForSend': waitedForSend,
    });
    final ChatActionAnswer answer;
    entry.inCall = true;
    try {
      answer = await sender.send(
        ChatActionRequest(
          chatId: pending.chatId,
          id: pending.id,
          action: pending.action,
        ),
      );
    } on Object {
      entry.inCall = false;
      // Offline the engine holds the job; online it fails it, and the
      // watch settles it as refused.
      rethrow;
    }
    entry.inCall = false;
    switch (answer) {
      case ChatActionAnswer$Applied():
        _applied(entry);
        return PublishOutcome.published();
      case ChatActionAnswer$Rejected(:final code):
        _rejected(entry, code);
        return const PublishOutcome.rejected(reason: _rejectedCode);
      case ChatActionAnswer$Unreachable(:final retryAfter):
        _report(ChatEventLevel.warning, OutboxOp.actionUnreachable, entry, {
          'retryAfter': ?retryAfter?.inMilliseconds,
        });
        return PublishOutcome.unreachable(retryAfter: retryAfter);
    }
  }

  static const String _rejectedCode = 'chat.action.rejected';
  static const String _goneCode = 'chat.action.gone';

  // --- Settling --------------------------------------------------------------

  /// Takes [entry] out; answers whether it was the newest of its kind and
  /// target.
  bool _remove(_Entry entry) {
    _$entries.remove(entry.pending.id);
    final key = _keyOfPending(entry.pending);
    if (identical(_$latest[key], entry)) {
      _$latest.remove(key);
      return true;
    }
    return false;
  }

  void _applied(_Entry entry) {
    final newest = _remove(entry);
    _report(ChatEventLevel.info, OutboxOp.actionApplied, entry, {
      'superseded': !newest,
    });
    if (newest) {
      _onSettled(ActionSettlement.applied(entry.pending));
      return;
    }
    // The server holds this one now: a later one goes back to it.
    if (_$latest[_keyOfPending(entry.pending)] case final later?) {
      later.pending = later.pending.withBase(entry.pending.action);
    }
  }

  void _rejected(_Entry entry, String code) {
    final newest = _remove(entry);
    final revert =
        _policy.ruleOf(entry.pending.action.kind).onRejected ==
        ActionRejection.revert;
    _report(ChatEventLevel.warning, OutboxOp.actionRejected, entry, {
      'superseded': !newest,
      'revert': revert,
    });
    if (newest) {
      _onSettled(
        ActionSettlement.rejected(entry.pending, code, revert: revert),
      );
    }
  }

  void _drop(_Entry entry, String reason) {
    final newest = _remove(entry);
    _report(ChatEventLevel.info, OutboxOp.actionDiscarded, entry, {
      'reason': reason,
    });
    if (newest) _onSettled(ActionSettlement.dropped(entry.pending));
  }

  // --- Restart and the jobs' end ---------------------------------------------

  /// The pending actions of [chatId], newest per kind and target: after a
  /// restart, read back from their jobs, so the host applies each one
  /// again (a deleted message hidden, a read mark counted). The first call
  /// per chat restores; later calls answer the actions as they are now.
  ///
  /// A job that already ended is not pending: a refused one is cleared
  /// now, with no settlement. A record that does not decode is reported
  /// (`actionRecordUnreadable`) and its job left alone. Reports
  /// `actionsRestored`.
  Future<List<PendingAction>> pendingFor(ChatId chatId) {
    _checkNotDisposed();
    return _$restores[chatId] ??= _restore(chatId);
  }

  Future<List<PendingAction>> _restore(ChatId chatId) async {
    final jobs = await _transfers
        .watchJobs(
          PublishJobFilter(
            tagPrefix: ChatEdits.tagPrefixOf(chatId),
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
      final entry = _$entries[pending.id] = _Entry(pending)..job = job.id;
      // Created in order, and older than this run's: the last one of a
      // kind and target is its newest, unless this run put one already.
      final key = _keyOfPending(pending);
      final current = _$latest[key];
      if (current == null || current.restored) {
        _$latest[key] = entry..restored = true;
      }
    }
    _$restoredChats.add(chatId);
    _$restoreWaiters.remove(chatId)?.complete();
    _watch(chatId);
    final restored = pendingIn(chatId);
    ChatDiagnostics.current.emit(
      ChatEventLevel.info,
      ChatEventCategory.outbox,
      OutboxOp.actionsRestored,
      correlation: ChatCorrelation(chatId: chatId),
      fields: () => {'pending': restored.length, 'settled': settled},
    );
    return restored;
  }

  PendingAction? _pendingOf(ChatId chatId, PublishJobSnapshot job) {
    final payload = _transfers.payloadOf(job.id);
    if (payload == null) return null;
    try {
      final record = const PendingActionRecordCodec().decode(payload);
      if (record.kind == PendingActionKind.edit || record.chatId != chatId) {
        return null;
      }
      return PendingAction(
        chatId: chatId,
        id: ActionId(record.id),
        action: ChatAction.decode(record.kind, record.target, record.payload),
        base: switch (record.base) {
          final base? => ChatAction.decode(record.kind, record.target, base),
          null => null,
        },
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

  /// Follows [chatId]'s action jobs: one that failed is cleared from the
  /// journal, and settled as refused when it had not been (the sender
  /// threw while online).
  void _watch(ChatId chatId) {
    if (_$watches.containsKey(chatId)) return;
    _$watches[chatId] = _transfers
        .watchJobs(
          PublishJobFilter(
            tagPrefix: ChatEdits.tagPrefixOf(chatId),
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
        if (entry != null && !entry.inCall) _rejected(entry, '$reason');
        _transfers.cancel(job.id);
      }
    }
  }

  // --- Lifecycle ---------------------------------------------------------------

  /// Journals every held action, then stops watching the jobs; they stay
  /// in the engine's journal and go on in the next run. Idempotent.
  Future<void> dispose() async {
    if (_$disposed) return;
    _flush(null);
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
    if (_$disposed) throw StateError('The action log was disposed.');
  }

  static _Key _keyOf(
    ChatId chatId,
    PendingActionKind kind,
    ActionTarget target,
  ) => (chatId, kind, target.key);

  static _Key _keyOfPending(PendingAction pending) =>
      _keyOf(pending.chatId, pending.action.kind, pending.action.target);

  static void _report(
    ChatEventLevel level,
    OutboxOp op,
    _Entry entry,
    Map<String, Object> fields,
  ) {
    final pending = entry.pending;
    final target = pending.action.target;
    ChatDiagnostics.current.emit(
      level,
      ChatEventCategory.outbox,
      op,
      correlation: ChatCorrelation(
        chatId: pending.chatId,
        clientMessageId: switch (target) {
          ActionTarget$Message(
            message: EditTarget$Outgoing(:final clientMessageId),
          ) =>
            clientMessageId,
          _ => null,
        },
        jobId: entry.job,
      ),
      fields: () => {
        'kind': pending.action.kind.name,
        'target': switch (target) {
          ActionTarget$Message(:final message) => message.kind,
          ActionTarget$Chat() => 'chat',
        },
        if (target case ActionTarget$Message(
          message: EditTarget$Sent(:final serverMessageId),
        ))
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
    OutboxOp.actionRecordUnreadable,
    correlation: ChatCorrelation(chatId: chatId, jobId: job),
    fields: () => {'errorType': '${error.runtimeType}'},
  );

  static final Random _$random = Random.secure();

  static ActionId _$randomId() => ActionId(
    [
      for (var i = 0; i < 16; i++)
        _$random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join(),
  );
}

/// The reads of one chat's reactions that wait for the server:
/// `ChatActions.reactionReadsOf`.
@immutable
final class PendingReactionReads {
  /// The reads of [messages], and of [all] of them.
  const PendingReactionReads({this.messages = const {}, this.all = false});

  /// Nothing on its way.
  static const PendingReactionReads none = PendingReactionReads();

  /// The server ids of the messages whose reactions were read one by one.
  final Set<int> messages;

  /// Whether every reaction of the chat was read at once.
  final bool all;

  @override
  bool operator ==(Object other) =>
      other is PendingReactionReads &&
      other.all == all &&
      other.messages.length == messages.length &&
      other.messages.containsAll(messages);

  @override
  int get hashCode => Object.hash(all, Object.hashAllUnordered(messages));

  @override
  String toString() =>
      'PendingReactionReads(${messages.length} messages, all: $all)';
}

typedef _Key = (ChatId, PendingActionKind, String);

/// One action this run knows: held (no job yet), or journaled, with its
/// call's state.
final class _Entry {
  _Entry(this.pending);

  /// The action; its base moves when an earlier one of its kind and target
  /// is applied.
  PendingAction pending;

  /// Its job; null while it is held for its kind's delay.
  PublishJobId? job;

  /// The delay while it is held.
  _Hold? hold;

  /// Whether its sender call is out.
  bool inCall = false;

  /// Whether it was read back from an earlier run's journal.
  bool restored = false;
}

/// A burst's delay: its timer journals the newest action of the burst.
final class _Hold {
  _Hold(this.entry);

  _Entry entry;
  Timer? timer;
}

/// The engine's view of the actions: one publisher for every chat.
final class _ActionPublisher implements Publisher {
  _ActionPublisher(this._actions, this._sender);

  final ChatActions _actions;
  final ChatActionSender _sender;

  @override
  Future<PublishOutcome> publish(
    Uint8List payload,
    Map<String, PublishItemRefs> items,
    String idempotencyKey,
  ) => _actions._publish(_sender, payload);
}
