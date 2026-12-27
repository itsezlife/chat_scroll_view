import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/src/actions/chat_action.dart';
import 'package:chat_outbox/src/actions/chat_actions.dart';
import 'package:chat_outbox/src/appearance/outgoing_appearance_policy.dart';
import 'package:chat_outbox/src/binding/outbox_history.dart';
import 'package:chat_outbox/src/binding/outbox_id_store.dart';
import 'package:chat_outbox/src/binding/outbox_numbering.dart';
import 'package:chat_outbox/src/binding/outbox_row_adapter.dart';
import 'package:chat_outbox/src/binding/outbox_send_phase.dart';
import 'package:chat_outbox/src/binding/outbox_staged_send.dart';
import 'package:chat_outbox/src/diagnostics/outbox_op.dart';
import 'package:chat_outbox/src/edits/chat_edits.dart';
import 'package:chat_outbox/src/edits/pending_edit.dart';
import 'package:chat_outbox/src/ids/local_ids.dart';
import 'package:chat_outbox/src/ids/outgoing_id_strategy.dart';
import 'package:chat_outbox/src/ids/sequential_server_ids.dart';
import 'package:chat_outbox/src/message/delivery_mark.dart';
import 'package:chat_outbox/src/message/outgoing_ids.dart';
import 'package:chat_outbox/src/message/outgoing_message.dart';
import 'package:chat_outbox/src/message/outgoing_status.dart';
import 'package:chat_outbox/src/outbox/chat_outbox.dart';
import 'package:chat_outbox/src/outbox/outgoing_cancel.dart';
import 'package:chat_outbox/src/outbox/outgoing_receipts.dart';
import 'package:chat_outbox/src/outbox/outgoing_retry.dart';
import 'package:chat_outbox/src/send/outgoing_clock.dart';
import 'package:chat_outbox/src/send/outgoing_message_sender.dart';
import 'package:chat_outbox/src/send/outgoing_send_item.dart';
import 'package:chat_outbox/src/send/outgoing_take.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:mpx_transfer/mpx_transfer.dart' show SourceBytes;

/// Hears a send start and end ([OutboxChatBinding.addSendPhaseListener]).
typedef OutboxSendPhaseListener =
    void Function(OutgoingMessage message, OutboxSendPhase phase);

/// Hears a send or a retry the chat's capabilities refused, or the server
/// denied ([OutboxChatBinding.addDeniedListener]).
typedef OutboxDeniedListener =
    void Function(CapabilityAction action, DenialReason reason);

/// Finds the bytes of the items of [message], which failed as their sources
/// were lost, for a retry ([OutboxChatBinding.retry]): by item id, an item
/// left out being tried from where it was. Null gives the retry up.
typedef OutboxLostSources =
    Future<Map<MediaItemId, SourceBytes>?> Function(OutgoingMessage message);

/// Hears a pending edit end ([OutboxChatBinding.addEditSettledListener]).
typedef OutboxEditSettledListener<E> =
    void Function(EditSettlement<E> settlement);

/// Hears the chat read further elsewhere
/// ([OutboxChatBinding.addReadElsewhereListener]): up to which server
/// message id.
typedef OutboxReadElsewhereListener = void Function(int upTo);

/// Told of the messages, by server id, whose reactions account sync changed.
typedef OutboxReactedListener = void Function(Set<int> messages);

/// Told of the messages, by server id, whose content was opened: a voice
/// heard, a round video seen, on this device or another; and when, by the
/// server's clock (null when it did not say).
typedef OutboxOpenedListener = void Function(Map<int, DateTime?> messages);

/// Binds one chat's [ChatDataSource] to the account's outbox: the outgoing
/// rows and what they become, the user's edits and deletes over the rows
/// they name until the server confirms them, and the server's own messages
/// among them, without a twin of any.
///
/// It composes what the package has and keeps no message of its own:
/// [ChatOutbox] sends, [ChatEdits] and [ChatActions] hold what is pending,
/// [OutgoingReceipts] matches echoes and knows the read point,
/// [OutgoingClock] dates rows. The host's message model comes in through an
/// [OutboxRowAdapter]; [M] is its payload, [E] the content of an edit.
///
/// ## Lifetime
///
/// | Step | The host |
/// | --- | --- |
/// | create | makes one binding per chat, on the chat's first open or first restored message, over the data source the chat keeps from then on; the outbox's callbacks for the chat go to it (the `on…` methods, [rowOf], [idStrategy], [capabilities], [feedback]) |
/// | [restore] | awaits it on every open, before the chat's first send; the work runs once |
/// | an open screen | adds its listeners and [followCapabilities], and takes them away as it closes; the binding, its rows and its sends stay |
/// | [dispose] | ends the bindings with the account, before the outbox and before the data sources. The binding disposes nothing it was given |
///
/// A disposed binding, or one whose data source is disposed, does nothing:
/// calls answer null or return, no listener hears anything.
///
/// ## Order of a restore
///
/// 1. The server's stored messages at their kept local ids
///    ([OutboxNumbering.local]), as one insert that moves no reader.
/// 2. The outbox's own messages, a failed one back between them.
/// 3. Stored messages without a kept id, at the end; one the outbox still
///    held as unsent settles it.
/// 4. Pending edits shown, rows under a pending delete taken out.
///
/// Changes from account sync that arrive meanwhile wait for it.
final class OutboxChatBinding<M, E extends Object> {
  /// The binding of [chatId]'s [source] to [outbox] and its [edits],
  /// [actions], [receipts] and [clock], building rows with [rows].
  ///
  /// It takes the source's `identityOf` (and a [CachedChatHistory]'s
  /// `showsUnconfirmed`). [numbering] says who numbers the rows. With
  /// [sync] the binding follows the chat's committed changes from [restore]
  /// on; a host without it hands messages to [deliver] and moves the read
  /// point through [receipts]. [delivery] is the kind of chat the marks
  /// follow ([deliveryOf]).
  OutboxChatBinding({
    required this.chatId,
    required ChatDataSource source,
    required ChatOutbox<M> outbox,
    required ChatEdits<E> edits,
    required ChatActions actions,
    required OutgoingReceipts receipts,
    required OutgoingClock clock,
    required OutboxRowAdapter<M, E> rows,
    required OutboxNumbering numbering,
    SyncEngine? sync,
    DeliveryChat delivery = DeliveryChat.group,
  }) : _$delivery = delivery,
       _source = source,
       _outbox = outbox,
       _edits = edits,
       _actions = actions,
       _receipts = receipts,
       _clock = clock,
       _rows = rows,
       _numbering = numbering,
       _sync = sync {
    source.identityOf = (message) => _$identities[message];
    if (source case final CachedChatHistory cached) {
      // A row under a pending edit shows what the server does not hold: the
      // cache keeps the server's version until the edit is applied.
      cached.showsUnconfirmed = (message) => isEditPendingAt(message.id);
    }
  }

  /// The chat.
  final ChatId chatId;

  /// The kind of chat the marks of the user's messages follow. A host that
  /// learns it after it made the binding sets it then; [deliveryChanges]
  /// tells of a new one.
  DeliveryChat get delivery => _$delivery;
  set delivery(DeliveryChat value) {
    if (value == _$delivery) return;
    _$delivery = value;
    _changed();
  }

  DeliveryChat _$delivery;

  final ChatDataSource _source;
  final ChatOutbox<M> _outbox;
  final ChatEdits<E> _edits;
  final ChatActions _actions;
  final OutgoingReceipts _receipts;
  final OutgoingClock _clock;
  final OutboxRowAdapter<M, E> _rows;
  final OutboxNumbering _numbering;
  final SyncEngine? _sync;

  /// The outgoing rows, by the row objects: a row the tail moves keeps its
  /// object, so its identity follows it.
  final Expando<ClientMessageId> _$identities = Expando('clientMessageId');

  /// Each outgoing message's status as last reported. Read on every row
  /// build, where the outbox's own lookup would report an echo match.
  final Map<ClientMessageId, OutgoingStatus> _$statuses = {};

  /// Whether the list showed its newest message as each message was sent.
  final Map<ClientMessageId, bool> _$atBottomAtSend = {};

  /// The messages a retry is under way for.
  final Set<ClientMessageId> _$retrying = {};

  /// Which client message id each confirmed row was sent under, by row id.
  final Map<int, ClientMessageId> _$sentClientIds = {};

  /// Under local numbering, the row of each server message the binding
  /// placed or confirmed, by server id, and the reverse.
  final Map<int, int> _$localIds = {};
  final Map<int, int> _$serverIds = {};

  /// Kept ids whose messages the history has not answered for yet; null
  /// until the store was read, when nothing may be written over it.
  Map<int, int>? _$kept;

  /// The newest read mark this device put, a server id: a read update at or
  /// below it is this device's own coming back.
  int _$ownReadMark = -1;

  final List<ChatCapabilitiesSource> _$capabilities = [];
  final _Listeners<OutboxSendPhaseListener> _$sendPhase = _Listeners();
  final _Listeners<OutboxDeniedListener> _$denied = _Listeners();
  final _Listeners<OutboxEditSettledListener<E>> _$editSettled = _Listeners();
  final _Listeners<OutboxReadElsewhereListener> _$readElsewhere = _Listeners();
  final _Listeners<OutboxReactedListener> _$reacted = _Listeners();
  final _Listeners<OutboxOpenedListener> _$opened = _Listeners();
  final _Listeners<VoidCallback> _$historyStale = _Listeners();

  final ValueNotifier<int> _$revision = ValueNotifier(0);

  void Function()? _$stopSync;
  Future<void>? _$restoring;
  Future<void> _$work = Future.value();
  int _$working = 0;
  Future<void> _$idsWritten = Future.value();
  bool _$historyOwed = false;
  bool _$idsOwed = false;
  bool _$followsData = false;
  bool _$overlayScheduled = false;
  bool _$disposed = false;

  bool get _gone => _$disposed || _source.isDisposed;

  void _changed() {
    if (!_$disposed) _$revision.value++;
  }

  // --- Listeners ------------------------------------------------------------

  /// Adds [listener] to hear each send start and end, a retry included.
  void addSendPhaseListener(OutboxSendPhaseListener listener) =>
      _listen(_$sendPhase, listener);

  /// Stops [listener].
  void removeSendPhaseListener(OutboxSendPhaseListener listener) =>
      _$sendPhase.remove(listener);

  /// Adds [listener] to hear each refused send and server denial.
  void addDeniedListener(OutboxDeniedListener listener) =>
      _listen(_$denied, listener);

  /// Stops [listener].
  void removeDeniedListener(OutboxDeniedListener listener) =>
      _$denied.remove(listener);

  /// Adds [listener] to hear each pending edit end, its row already showing
  /// the outcome; the host tells the user of a rejected one.
  void addEditSettledListener(OutboxEditSettledListener<E> listener) =>
      _listen(_$editSettled, listener);

  /// Stops [listener].
  void removeEditSettledListener(OutboxEditSettledListener<E> listener) =>
      _$editSettled.remove(listener);

  /// Adds [listener] to hear the chat read further on another device, never
  /// this device's own mark coming back. Needs account sync.
  void addReadElsewhereListener(OutboxReadElsewhereListener listener) =>
      _listen(_$readElsewhere, listener);

  /// Stops [listener].
  void removeReadElsewhereListener(OutboxReadElsewhereListener listener) =>
      _$readElsewhere.remove(listener);

  /// Adds [listener] to hear of messages whose reactions changed on the
  /// server, once the change's own messages are placed.
  void addReactedListener(OutboxReactedListener listener) =>
      _listen(_$reacted, listener);

  /// Stops [listener].
  void removeReactedListener(OutboxReactedListener listener) =>
      _$reacted.remove(listener);

  /// Adds [listener] to hear of messages whose content was opened, once the
  /// change's own messages are placed. Nothing closes one again, so the host
  /// marks their rows and asks nobody.
  void addOpenedListener(OutboxOpenedListener listener) =>
      _listen(_$opened, listener);

  /// Stops [listener].
  void removeOpenedListener(OutboxOpenedListener listener) =>
      _$opened.remove(listener);

  /// Adds [listener] to hear that account sync could not list what changed
  /// in the chat. Under local numbering the stored messages are placed by
  /// then; the host puts its unread boundary back at the read mark.
  void addHistoryStaleListener(VoidCallback listener) =>
      _listen(_$historyStale, listener);

  /// Stops [listener].
  void removeHistoryStaleListener(VoidCallback listener) =>
      _$historyStale.remove(listener);

  void _listen<F extends Function>(_Listeners<F> listeners, F listener) {
    if (!_$disposed) listeners.add(listener);
  }

  // --- What the outbox asks of the chat --------------------------------------

  /// The chat's id strategy, for the outbox's `idStrategyOf`.
  late final OutgoingIdStrategy idStrategy = switch (_numbering) {
    OutboxNumbering$Server() => SequentialServerIds(
      chatId: chatId,
      tail: OutgoingTailTarget.of(_source),
    ),
    OutboxNumbering$Local() => _localStrategy,
  };

  late final LocalIds _localStrategy = LocalIds(
    chatId: chatId,
    tail: OutgoingTailTarget.of(_source),
  );

  /// The chat's capabilities, for the outbox's `capabilitiesOf`: the ones
  /// followed last, or null while none are.
  ChatCapabilitiesSource? get capabilities => _$capabilities.lastOrNull;

  /// Takes [source] as the chat's capabilities until the answered function
  /// is called. A screen that opens before another of the chat closed
  /// takes over, and the one closing takes only its own away.
  void Function() followCapabilities(ChatCapabilitiesSource source) {
    if (_$disposed) return () {};
    _$capabilities.add(source);
    var held = true;
    return () {
      if (!held) return;
      held = false;
      _$capabilities.remove(source);
    };
  }

  /// The chat's denial feedback, for the outbox's `feedbackOf`: each denial
  /// goes to the denied listeners.
  late final CapabilityFeedback feedback = CapabilityFeedback(
    onDenied: (action, reason) {
      for (final listener in _$denied.snapshot) {
        listener(action, reason);
      }
    },
  );

  /// The row of [message], for the outbox's `rowOf`: dated by its stamp,
  /// raised to a message the server stored since.
  IChatMessage rowOf(OutgoingMessage message, M payload) => _identified(
    _rows.rowOf(
      message,
      payload,
      at: _clock.shown(chatId, _rows.sentAtOf(payload) ?? _clock.now()),
    ),
    message.clientMessageId,
  );

  /// The row of a message whose payload cannot be read, for the outbox's
  /// `undecodableRowOf`.
  IChatMessage undecodableRowOf(OutgoingMessage message) => _identified(
    _rows.undecodableRowOf(message, at: _clock.shown(chatId, _clock.now())),
    message.clientMessageId,
  );

  IChatMessage _identified(IChatMessage row, ClientMessageId? id) {
    if (id != null) _$identities[row] = id;
    return row;
  }

  // --- Restore ---------------------------------------------------------------

  /// Puts back what an earlier run left of the chat, in the order the class
  /// describes, and starts following account sync. The host awaits it on
  /// every open; it runs once, and again only after it threw or a read of
  /// the host's history failed.
  Future<void> restore() {
    if (_gone) return Future.value();
    _$stopSync ??= _sync?.followChat(CachedChatId(chatId), _onSync);
    if (_$restoring case final restoring? when !_$historyOwed) {
      return restoring;
    }
    _$historyOwed = false;
    final restoring = _$restoring = _queued(_restore);
    unawaited(
      restoring.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_$restoring, restoring)) _$restoring = null;
        },
      ),
    );
    return restoring;
  }

  Future<void> _restore() async {
    final unplaced = switch (_numbering) {
      final OutboxNumbering$Local local => await _restoreHistory(local),
      OutboxNumbering$Server() => const <OutboxStoredMessage>[],
    };
    if (_gone) return;
    for (final message in await _outbox.pendingFor(chatId)) {
      _$statuses.putIfAbsent(message.clientMessageId, () => message.status);
    }
    if (_gone) return;
    for (final stored in unplaced) {
      if (stored.clientMessageId case final id?
          when !_isPlaced(stored.serverId)) {
        _outbox.settleFromHistory(chatId, id, serverId: stored.serverId);
      }
      _receive(stored);
    }
    await (_edits.pendingFor(chatId), _actions.pendingFor(chatId)).wait;
    if (_gone) return;
    if (_actions.readMarkOf(chatId) case final mark?
        when mark > _$ownReadMark) {
      _$ownReadMark = mark;
    }
    if (!_$followsData) {
      _$followsData = true;
      _source.addDataListener(_onData);
    }
    _overlay();
    _changed();
  }

  /// Inserts the stored messages that have a kept local id free, and
  /// answers the others.
  Future<List<OutboxStoredMessage>> _restoreHistory(
    OutboxNumbering$Local local,
  ) async {
    final (kept, stored) = await (_keptIds(local), _readHistory(local)).wait;
    if (_gone) return const [];
    final rows = <IChatMessage>[];
    final taken = <int>{};
    final unplaced = <OutboxStoredMessage>[];
    for (final message in stored) {
      if (_isPlaced(message.serverId)) continue;
      final localId = kept[message.serverId];
      if (localId == null ||
          _source.getMessage(localId) != null ||
          !taken.add(localId)) {
        unplaced.add(message);
        continue;
      }
      _map(message.serverId, localId, message.clientMessageId);
      _reportPlaced(message.serverId, localId, 'restored');
      rows.add(_rows.renumbered(message.message, localId));
    }
    // The history answered for every kept id it still has.
    if (!_$historyOwed) _$kept = _$kept == null ? null : {};
    if (_$idsOwed) _persistIds();
    _source.insertMessages(rows, reason: 'history', followSelf: false);
    return unplaced;
  }

  Future<Map<int, int>> _keptIds(OutboxNumbering$Local local) async {
    if (_$kept case final kept?) return kept;
    try {
      return _$kept = await local.ids?.read(chatId) ?? const {};
    } on Object catch (error) {
      _reportFailure(OutboxOp.idsReadFailed, error);
      return const {};
    }
  }

  // The messages at [ids], or the whole history, in ascending id; nothing
  // when the read fails, which the next restore makes good.
  Future<List<OutboxStoredMessage>> _readHistory(
    OutboxNumbering$Local local, [
    Set<int>? ids,
  ]) async {
    try {
      final stored = await switch (ids) {
        final ids? => local.history.messagesAt(chatId, ids),
        null => local.history.messagesOf(chatId),
      };
      return [...stored]..sort((a, b) => a.serverId.compareTo(b.serverId));
    } on Object catch (error) {
      _$historyOwed = true;
      _reportFailure(OutboxOp.historyReadFailed, error, {'whole': ids == null});
      return const [];
    }
  }

  // One piece of work on the chat's history at a time, in order: a change
  // heard while an earlier one is being read is placed after it.
  Future<void> _queued(Future<void> Function() work) {
    _$working++;
    final done = _$work
        .then((_) => _gone ? null : work())
        .whenComplete(() => _$working--);
    _$work = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  // --- The id map ------------------------------------------------------------

  bool _isPlaced(int serverId) => switch (_numbering) {
    OutboxNumbering$Local() => _$localIds.containsKey(serverId),
    OutboxNumbering$Server() => _source.getMessage(serverId) != null,
  };

  void _map(int? serverId, int id, ClientMessageId? clientMessageId) {
    if (clientMessageId != null) _$sentClientIds[id] = clientMessageId;
    if (serverId == null || _numbering is! OutboxNumbering$Local) return;
    _$localIds[serverId] = id;
    _$serverIds[id] = serverId;
  }

  // Each write waits for the one before it, so the store ends with the
  // latest map. A map changed before the kept one was read is written once
  // it is.
  void _persistIds() {
    final kept = _$kept;
    _$idsOwed = kept == null;
    if (kept == null) return;
    if (_numbering case OutboxNumbering$Local(:final ids?)) {
      final map = {
        // A kept row another message took since is no longer its place.
        for (final MapEntry(key: serverId, value: id) in kept.entries)
          if (!_$serverIds.containsKey(id)) serverId: id,
        ..._$localIds,
      };
      final before = _$idsWritten;
      _$idsWritten = _writeIds(ids, map, before);
    }
  }

  Future<void> _writeIds(
    OutboxIdStore ids,
    Map<int, int> map,
    Future<void> before,
  ) async {
    await before;
    try {
      await ids.write(chatId, map);
    } on Object catch (error) {
      _reportFailure(OutboxOp.idsWriteFailed, error);
    }
  }

  void _forget(int id) {
    _$sentClientIds.remove(id);
    if (_$serverIds.remove(id) case final serverId?) {
      _$localIds.remove(serverId);
      _persistIds();
    }
  }

  /// The server id of the message at row [id].
  int serverIdOf(int id) => _$serverIds[id] ?? id;

  /// The row of the server's message [serverId], loaded or not: its own id for
  /// one the binding did not place; null when that row is another message's.
  int? rowOfServer(int serverId) => _rowIdOf(EditTarget.sent(serverId));

  /// The row a read mark at the server's [serverId] names: that message's,
  /// else the newest row of a placed message before it, else [serverId]
  /// itself.
  int rowOfReadMark(int serverId) {
    if (_$localIds[serverId] case final row?) return row;
    int? newest;
    for (final MapEntry(key: server, value: row) in _$localIds.entries) {
      if (server <= serverId && (newest == null || row > newest)) newest = row;
    }
    return newest ?? serverId;
  }

  /// The confirmed row sent under [id], if any.
  int? _sentRowOf(ClientMessageId id) {
    for (final MapEntry(:key, :value) in _$sentClientIds.entries) {
      if (value == id) return key;
    }
    return null;
  }

  // --- The server's messages -------------------------------------------------

  /// Places [stored], a message the server delivered outside account sync,
  /// for a host without it. The echo of the user's own message makes no
  /// second row. Placed at once, or after a restore or an account sync change
  /// still under way.
  Future<void> deliver(OutboxStoredMessage stored) async {
    if (_$working > 0) return _queued(() async => _receiveDelivered(stored));
    _receiveDelivered(stored);
  }

  void _receiveDelivered(OutboxStoredMessage stored) {
    // The answer placed the message before its echo came: only the outbox's
    // lookup, which reports the match, is left to do.
    if (stored.clientMessageId case final id? when _isPlaced(stored.serverId)) {
      _outbox.byClientMessageId(chatId, id);
      return;
    }
    _receive(stored);
  }

  void _onSync(SyncChatChanges changes) =>
      unawaited(_queued(() => _follow(changes)));

  Future<void> _follow(SyncChatChanges changes) async {
    if (_numbering case final OutboxNumbering$Local local) {
      final missing = {
        for (final id in changes.upserted)
          if (!_isPlaced(id)) id,
      };
      final stored = switch (changes.tooLong) {
        true => await _readHistory(local),
        false when missing.isNotEmpty => await _readHistory(local, missing),
        false => const <OutboxStoredMessage>[],
      };
      if (_gone) return;
      stored.forEach(_receive);
      _remove([
        for (final id in changes.deleted) ?_$localIds[id],
      ], 'sync-delete');
    }
    if (changes.reacted.isNotEmpty) {
      for (final listener in _$reacted.snapshot) {
        listener(changes.reacted);
      }
    }
    if (changes.opened.isNotEmpty) {
      for (final listener in _$opened.snapshot) {
        listener(changes.opened);
      }
    }
    if (changes.tooLong) {
      for (final listener in _$historyStale.snapshot) {
        listener();
      }
    }
    if (changes.readInboxMaxId case final mark? when mark > _$ownReadMark) {
      for (final listener in _$readElsewhere.snapshot) {
        listener(mark);
      }
    }
  }

  // A stored message the chat may have no row for: the user's own one is the
  // outbox's while it holds its row, and settles it when it had failed.
  void _receive(OutboxStoredMessage stored) {
    final OutboxStoredMessage(:serverId, clientMessageId: id) = stored;
    if (_gone || _isPlaced(serverId)) return;
    // The user deleted it, the delete still on its way.
    final deleted = _pendingDeletes;
    if (deleted.contains(EditTarget.sent(serverId))) return;
    if (id != null) {
      if (deleted.contains(EditTarget.outgoing(id))) return;
      switch (_receipts.matchEcho(chatId, id, serverId: serverId)) {
        case EchoMatch$Own(:final message) when _holdsRowOf(message):
          if (_sentRowOf(id) case final row?) {
            _map(serverId, row, id);
            _persistIds();
          }
          return;
        // Settled as sent before this message was read: its row left, and
        // this is the one to show.
        case EchoMatch$Own() || EchoMatch$Settled() || EchoMatch$None():
          break;
      }
    }
    _place(stored.message, serverId, id);
  }

  bool _holdsRowOf(OutgoingMessage message) {
    final id = message.clientMessageId;
    return switch (message.status) {
      OutgoingStatus$Sent() =>
        _sentRowOf(id) != null ||
            idStrategy.positionOf(id) != null ||
            idStrategy.held.containsKey(id),
      _ => true,
    };
  }

  // [message] above the rows still sending and below every other: at the
  // next local id, or at the server's.
  void _place(IChatMessage message, int serverId, ClientMessageId? id) {
    final row = switch (_numbering) {
      OutboxNumbering$Local() => _rows.renumbered(
        message,
        _localStrategy.nextIncomingId,
      ),
      OutboxNumbering$Server() => message,
    };
    _map(serverId, row.id, id);
    _persistIds();
    if (!idStrategy.incoming([row])) {
      _source.insertMessage(row, reason: 'server', followSelf: false);
    }
    _reportPlaced(serverId, row.id, 'placed');
  }

  void _remove(Iterable<int> ids, String reason) {
    final held = [
      for (final id in ids)
        if (_source.getMessage(id) != null) id,
    ];
    if (held.isNotEmpty) _source.removeMessages(held, reason: reason);
  }

  // --- Sending ---------------------------------------------------------------

  /// Whether a send of the chat is in flight; see [ChatOutbox.sendInFlight].
  ValueListenable<bool> get sendInFlight => _outbox.sendInFlight(chatId);

  /// Sends [send] as one message; null when the chat's capabilities refuse
  /// it (the denied listeners hear why).
  ///
  /// [payload] gets the time to stamp the message with: the server's clock,
  /// never before the chat's newest confirmed message. [itemIds], [origins]
  /// and [itemOf] are [ChatOutbox.send]'s. [atBottom] is whether the list
  /// shows its newest message now, for the row's appearance
  /// ([appearanceAt]): the row may be built only once the list scrolled to
  /// it. [ahead] is [ChatOutbox.send]'s: a send made while [restore] runs.
  OutgoingMessage? send(
    PlannedSend send, {
    required M Function(DateTime sentAt) payload,
    List<MediaItemId>? itemIds,
    List<Rect?>? origins,
    OutgoingSendItemResolver? itemOf,
    bool? atBottom,
    bool ahead = false,
  }) {
    if (_gone) return null;
    final message = _outbox.send(
      chatId,
      send,
      payload: payload(_stamp()),
      itemIds: itemIds,
      origins: origins,
      itemOf: itemOf,
      ahead: ahead,
    );
    return message == null ? null : _sending(message, atBottom: atBottom);
  }

  /// Sends the recording [take] as one message; null when the chat's
  /// capabilities refuse it. [payload] also gets the take's media item;
  /// [itemOf], [itemId] and [origin] are [ChatOutbox.sendTake]'s, the rest is as for
  /// [send].
  OutgoingMessage? sendTake(
    OutgoingTake take, {
    required M Function(MediaItem item, DateTime sentAt) payload,
    required OutgoingTakeResolver itemOf,
    MediaItemId? itemId,
    Rect? origin,
    bool? atBottom,
    bool ahead = false,
  }) {
    if (_gone) return null;
    final sentAt = _stamp();
    final message = _outbox.sendTake(
      chatId,
      take,
      payload: (item) => payload(item, sentAt),
      itemOf: itemOf,
      itemId: itemId,
      origin: origin,
      ahead: ahead,
    );
    return message == null ? null : _sending(message, atBottom: atBottom);
  }

  OutgoingMessage _sending(OutgoingMessage message, {bool? atBottom}) {
    if (atBottom != null) _$atBottomAtSend[message.clientMessageId] = atBottom;
    _$statuses[message.clientMessageId] = message.status;
    _changed();
    _tellPhase(message, OutboxSendPhase.started);
    return message;
  }

  /// Sends a pick split into [sends] at the platform's pace
  /// ([OutgoingAppearancePolicy.batchPace] of the outbox): each message
  /// once its own [OutboxStagedSend.ready] is done, or all together once
  /// every one's is, so a row appears with its pictures.
  ///
  /// No message waits longer than [wait] for its work. Answers each message
  /// as [send] does, once the last one is in; [onAccepted] hears each one
  /// as it goes. A message whose turn comes after [dispose] is not sent
  /// (null). [atBottom] is read at each message's turn; null from it, as
  /// from no list open by then, says nothing of the row's appearance.
  /// [ahead] is read there too ([send]).
  Future<List<OutgoingMessage?>> sendInTurn(
    List<OutboxStagedSend<M>> sends, {
    bool? Function()? atBottom,
    bool Function()? ahead,
    void Function(OutgoingMessage message, OutboxStagedSend<M> staged)?
    onAccepted,
    Duration wait = const Duration(seconds: 1),
  }) async {
    final messages = List<OutgoingMessage?>.filled(sends.length, null);
    await _outbox.appearance.batchPace.run(
      [for (var index = 0; index < sends.length; index++) index],
      ready: (index) => _ready(sends[index].ready, wait),
      send: (index) {
        final staged = sends[index];
        final message = messages[index] = send(
          staged.send,
          payload: staged.payload,
          itemIds: staged.itemIds,
          origins: staged.origins,
          itemOf: staged.itemOf,
          atBottom: atBottom?.call(),
          ahead: ahead?.call() ?? false,
        );
        if (message != null) onAccepted?.call(message, staged);
      },
    );
    return messages;
  }

  // A wait, not a condition: the message goes without what failed or was
  // late.
  static Future<void> _ready(
    Future<void> Function()? ready,
    Duration wait,
  ) async {
    if (ready == null) return;
    try {
      await ready().timeout(wait);
    } on Object {
      return;
    }
  }

  DateTime _stamp() {
    if (_source.getMessage(idStrategy.tip) case final newest?
        when _$identities[newest] == null) {
      _clock.observeMessage(chatId, newest.createdAt);
    }
    return _clock.stamp(chatId);
  }

  /// Retries the failed message [id]. One whose source was lost calls
  /// [sourcesFor] first, for the bytes of the items that failed (asked from
  /// the user, or made again); null when it has none, and nothing is retried.
  ///
  /// While a retry of the message is under way (the user is choosing a
  /// file), another is dropped ([OutgoingRetryOutcome.dropped]).
  Future<OutgoingRetryOutcome?> retry(
    ClientMessageId id, {
    OutboxLostSources? sourcesFor,
  }) async {
    if (_gone) return null;
    if (!_$retrying.add(id)) return OutgoingRetryOutcome.dropped;
    try {
      var sources = const <MediaItemId, SourceBytes>{};
      if ((_outbox.byClientMessageId(chatId, id), sourcesFor) case (
        final OutgoingMessage message &&
            OutgoingMessage(
              status: OutgoingStatus$Failed(
                failure: OutgoingFailure$SourceLost(),
              ),
            ),
        final sourcesFor?,
      )) {
        final found = await sourcesFor(message);
        if (found == null || _gone) return null;
        sources = found;
      }
      final outcome = _outbox.retry(chatId, id, sources: sources);
      if (outcome == OutgoingRetryOutcome.retried) {
        if (_outbox.byClientMessageId(chatId, id) case final message?) {
          _tellPhase(message, OutboxSendPhase.started);
        }
      }
      return outcome;
    } finally {
      _$retrying.remove(id);
    }
  }

  /// [retry] of the outgoing message at row [id]; null for any other row.
  Future<OutgoingRetryOutcome?> retryAt(
    int id, {
    OutboxLostSources? sourcesFor,
  }) async => switch (_outgoingAt(id)) {
    final outgoing? => retry(outgoing, sourcesFor: sourcesFor),
    null => null,
  };

  /// Deletes the outgoing message at row [id] ([ChatOutbox.delete]): its
  /// send is cancelled and its row leaves. Null for any other row.
  OutgoingCancelOutcome? deleteOutgoingAt(int id) => switch (_outgoingAt(id)) {
    final outgoing? when !_$disposed => _outbox.delete(chatId, outgoing),
    _ => null,
  };

  /// Cancels [item] of the outgoing message at row [id]
  /// ([ChatOutbox.cancelItem]). Null for any other row.
  OutgoingCancelOutcome? cancelItemAt(int id, MediaItemId item) =>
      switch (_outgoingAt(id)) {
        final outgoing? when !_$disposed => _outbox.cancelItem(
          chatId,
          outgoing,
          item,
        ),
        _ => null,
      };

  // --- Delete and read marks -------------------------------------------------

  /// Deletes the messages at rows [ids] for everyone; each row leaves now.
  ///
  /// | The message | Effect |
  /// | --- | --- |
  /// | on its way or failed | its send is cancelled; a copy the server stores all the same is deleted ([onStoredAfterCancel]) |
  /// | sent, or another's | a pending delete, kept across a restart with the row hidden, dropped silently when refused |
  /// | under a pending edit | the edit is cancelled first |
  void deleteMessages(Iterable<int> ids) {
    if (_gone) return;
    final gone = <int>[];
    for (final id in ids) {
      final target = _targetOf(id);
      if (_edits.isPending(chatId, target)) _edits.cancel(chatId, target);
      switch (deleteOutgoingAt(id)) {
        case OutgoingCancelOutcome.cancelled ||
            OutgoingCancelOutcome.dropped ||
            OutgoingCancelOutcome.itemDropped:
          break;
        case OutgoingCancelOutcome.tooLate ||
            OutgoingCancelOutcome.unknown ||
            null:
          _actions.put(chatId, ChatAction.delete(target, forEveryone: true));
          gone.add(id);
      }
    }
    _remove(gone, 'delete');
  }

  /// Puts the chat's read mark at the server's [upTo] through the action
  /// log, which sends the highest of a burst.
  void markRead(int upTo) {
    if (_gone) return;
    if (upTo > _$ownReadMark) _$ownReadMark = upTo;
    _actions.put(chatId, ChatAction.readMark(upTo));
  }

  /// What a read mark at row [id] names on the server: the message there, or
  /// the nearest one above it in the list that is not still unsent.
  int serverReadMarkAt(int id) {
    var probe = id;
    while (probe > 0 && (isSendingAt(probe) || isFailedAt(probe))) {
      probe--;
    }
    return serverIdOf(probe);
  }

  /// The highest read mark the server has not confirmed yet, or null.
  int? get pendingReadMark => _actions.readMarkOf(chatId);

  /// Sends the chat's held actions (a read mark in its delay) now: the user
  /// leaves the chat.
  void flushActions() {
    if (!_$disposed) _actions.flush(chatId);
  }

  List<EditTarget> get _pendingDeletes => [
    for (final pending in _actions.pendingIn(chatId))
      if (pending.action case ChatAction$Delete(:final message)) message,
  ];

  // --- Edits -----------------------------------------------------------------

  /// Edits the message at row [id] to [content]: the row shows it at once
  /// and [isEditPendingAt] holds until the server answers. A refusal takes
  /// the row back. Null, and nothing happens, for a row not sent yet or one
  /// the adapter has no content of.
  ///
  /// [items] is the media the edit brings, by item id ([ChatEdits.edit]).
  PendingEditOutcome? edit(
    int id,
    E content, {
    Map<MediaItemId, OutgoingSendItem> items = const {},
  }) {
    if (_gone || _outgoingAt(id) != null) return null;
    final base = switch (_source.getMessage(id)) {
      final row? => _rows.contentOf(row),
      null => null,
    };
    if (base == null) return null;
    final outcome = _edits.edit(
      chatId,
      _targetOf(id),
      edit: content,
      base: base,
      items: items,
    );
    if (pendingEditAt(id) case final pending?) {
      _show(id, pending.edit, base: pending.base);
    }
    _changed();
    return outcome;
  }

  /// Whether the chat takes [item], sent in [form], as what an edit brings; a
  /// refusal goes to the denied listeners.
  bool acceptsEditItem(AttachItem item, {SendForm form = SendForm.media}) =>
      !_gone && _outbox.acceptsEditItem(chatId, item, form: form);

  /// The edit of the message at row [id] the server has not applied yet, or
  /// null.
  PendingEdit<E>? pendingEditAt(int id) => _source.getMessage(id) == null
      ? null
      : _edits.pendingOf(chatId, _targetOf(id));

  /// Calls [release] once no send of the chat is on its way, nor an edit of
  /// the message at row [edited]: for a file they are prepared from.
  void whenSettled(VoidCallback release, {int? edited}) {
    final target = edited == null ? null : _targetOf(edited);
    final sending = _outbox.sendInFlight(chatId);
    final changes = Listenable.merge([sending, _$revision]);
    void look() {
      if (!_$disposed &&
          (sending.value ||
              target != null && _edits.isPending(chatId, target))) {
        return;
      }
      changes.removeListener(look);
      release();
    }

    changes.addListener(look);
    look();
  }

  /// Whether the message at row [id] has an edit the server has not applied
  /// yet.
  bool isEditPendingAt(int id) =>
      _source.getMessage(id) != null && _edits.isPending(chatId, _targetOf(id));

  /// Cancels the pending edit of the message at row [id]: the row goes back
  /// now or, with the edit's call out, once the server answers.
  PendingEditCancelOutcome cancelEditAt(int id) => _gone
      ? PendingEditCancelOutcome.none
      : _edits.cancel(chatId, _targetOf(id));

  // The message at [id] as an edit or a delete names it. Under local ids the
  // user's own is named by its client message id; at the server's ids, by
  // that id once it is sent, since only it finds the row after a restart.
  EditTarget _targetOf(int id) {
    final clientMessageId = switch (_numbering) {
      OutboxNumbering$Local() => clientMessageIdAt(id),
      OutboxNumbering$Server() => _outgoingAt(id),
    };
    return switch (clientMessageId) {
      final clientMessageId? => EditTarget.outgoing(clientMessageId),
      null => EditTarget.sent(serverIdOf(id)),
    };
  }

  // The row [target] names, or null when the chat shows it nowhere.
  int? _rowIdOf(EditTarget target) => switch (target) {
    EditTarget$Sent(serverMessageId: final id) =>
      // Unmapped, the message may be one the source held at its server id;
      // never a row that is known to be another message's.
      _$localIds[id] ??
          (_$serverIds.containsKey(id) ||
                  _$sentClientIds.containsKey(id) &&
                      _numbering is OutboxNumbering$Local ||
                  _outgoingAt(id) != null
              ? null
              : id),
    EditTarget$Outgoing(clientMessageId: final id) =>
      _sentRowOf(id) ?? idStrategy.positionOf(id) ?? idStrategy.held[id],
  };

  void _show(int id, E content, {E? base}) {
    if (_source.getMessage(id) case final row?) {
      if (_rows.showing(row, content, base: base) case final changed?) {
        _source.updateMessage(
          _identified(changed, _$identities[row]),
          reason: 'edit',
        );
      }
    }
  }

  /// Shows [row] in place of the one at its id, as the same message: the
  /// host changed what the outbox does not know of (its reactions).
  void replaceRow(IChatMessage row, {required String reason}) {
    if (_gone) return;
    if (_source.getMessage(row.id) case final shown?) {
      _source.updateMessage(
        _identified(row, _$identities[shown]),
        reason: reason,
      );
    }
  }

  void _showPendingEdits() {
    for (final PendingEdit(:target, :edit, :base) in _edits.pendingIn(chatId)) {
      if (_rowIdOf(target) case final id?) _show(id, edit, base: base);
    }
  }

  void _hidePendingDeletes() => _remove([
    for (final target in _pendingDeletes) ?_rowIdOf(target),
  ], 'delete');

  void _overlay() {
    _showPendingEdits();
    _hidePendingDeletes();
  }

  // A data change may be a fetch that brought a row back as the server has
  // it: what is pending goes over it again, once the change is through.
  void _onData() {
    if (_$overlayScheduled ||
        _edits.pendingIn(chatId).isEmpty && _pendingDeletes.isEmpty) {
      return;
    }
    _$overlayScheduled = true;
    scheduleMicrotask(() {
      _$overlayScheduled = false;
      if (!_gone) _overlay();
    });
  }

  // --- What a row shows ------------------------------------------------------

  /// Whether the row at [id] is an outgoing message that failed.
  bool isFailedAt(int id) => switch (_statusAt(id)) {
    OutgoingStatus$Failed() => true,
    _ => false,
  };

  /// Whether the row at [id] is an outgoing message on its way. A sent one
  /// under a pending edit is not, though it shows the clock.
  bool isSendingAt(int id) => switch (_statusAt(id)) {
    OutgoingStatus$Preparing() ||
    OutgoingStatus$Uploading() ||
    OutgoingStatus$Publishing() => true,
    _ => false,
  };

  // An outgoing row's status, sent for any other row; null for no row.
  OutgoingStatus? _statusAt(int id) => switch (_source.getMessage(id)) {
    final row? => switch (_$identities[row]) {
      // Placed and not reported on yet: on its way.
      final outgoing? =>
        _$statuses[outgoing] ?? const OutgoingStatus.preparing(),
      null => const OutgoingStatus.sent(),
    },
    null => null,
  };

  /// The mark of the user's own message at row [id]; null for a row the
  /// chat does not hold.
  DeliveryMark? deliveryOf(int id) => switch (_statusAt(id)) {
    final status? => DeliveryMark.of(
      status,
      chat: delivery,
      isRead: _receipts.isRead(chatId, serverIdOf(id)),
      editPending: _edits.isPending(chatId, _targetOf(id)),
    ),
    null => null,
  };

  /// Notifies when [deliveryOf] may answer otherwise: a status, a pending
  /// edit, the others' read point or [delivery], none of which moves the
  /// row.
  late final Listenable deliveryChanges = Listenable.merge([
    _$revision,
    _receipts.readPointOf(chatId),
  ]);

  /// How the row at [id] appears ([ChatOutbox.appearanceOf]), asked as it is
  /// first built; null for a row that is not a fresh send. [atBottom] counts
  /// only when the send did not say.
  OutgoingAppearance? appearanceAt(
    int id, {
    required bool atBottom,
    required bool reduceMotion,
    OutgoingAppearancePolicy? policy,
  }) => switch (clientMessageIdAt(id)) {
    final sent? => _outbox.appearanceOf(
      chatId,
      sent,
      atBottom: _$atBottomAtSend.remove(sent) ?? atBottom,
      reduceMotion: reduceMotion,
      policy: policy,
    ),
    null => null,
  };

  /// The client message id of the user's message at row [id], sent or not;
  /// null for any other row.
  ClientMessageId? clientMessageIdAt(int id) =>
      switch (_source.getMessage(id)) {
        final row? => _$identities[row] ?? _$sentClientIds[id],
        null => null,
      };

  ClientMessageId? _outgoingAt(int id) => switch (_source.getMessage(id)) {
    final row? => _$identities[row],
    null => null,
  };

  // --- What the outbox tells the chat ----------------------------------------

  /// The outbox's `onSent`: the outgoing row becomes the confirmed one,
  /// dated as the server stored it, and rows still waiting below it are
  /// raised to that date.
  void onSent(OutgoingSent<M> sent) {
    if (_gone) return;
    final OutgoingSent(:clientMessageId, :rowAt, :serverMessageId) = sent;
    final previous = switch (rowAt) {
      final at? => _source.getMessage(at),
      null => null,
    };
    final at = _clock.confirm(
      chatId,
      stamped:
          _rows.sentAtOf(sent.payload) ?? previous?.createdAt ?? _clock.now(),
      serverDate: sent.serverDate,
    );
    // Placed from the server's own copy already.
    if (rowAt == null && _sentRowOf(clientMessageId) != null) return;
    final confirmed = _rows.sentRowOf(sent, previous: previous, at: at);
    var position = sent.position;
    switch ((rowAt, _numbering)) {
      case (_?, _):
        _map(serverMessageId, position, clientMessageId);
        _source.updateMessage(confirmed, reason: 'outbox-sent');
      case (null, OutboxNumbering$Local()):
        // The row left; the message goes where a delivered one would.
        position = _localStrategy.nextIncomingId;
        final row = _rows.renumbered(confirmed, position);
        _map(serverMessageId, position, clientMessageId);
        if (!idStrategy.incoming([row])) {
          _source.insertMessage(row, reason: 'outbox-sent', followSelf: false);
        }
      case (null, OutboxNumbering$Server()):
        // The tail moved past the server's id while the call was out. The
        // message goes in the slot that left, unless a fetch filled it or
        // the chat does not reach it yet: then the source loads it.
        _map(serverMessageId, position, clientMessageId);
        if (position <= _source.nextInsertId &&
            _source.getMessage(position) == null) {
          _source.insertMessage(
            confirmed,
            reason: 'outbox-sent',
            followSelf: false,
          );
        }
    }
    _persistIds();
    _raiseAfter(position, at);
    _showPendingEdits();
  }

  // No outgoing row reads older than the confirmed one above it.
  void _raiseAfter(int position, DateTime at) {
    final raised = [
      for (var id = position + 1; id < _source.nextInsertId; id++)
        if (_source.getMessage(id) case final row?
            when _$identities[row] != null && row.createdAt.isBefore(at))
          _identified(_rows.redated(row, at), _$identities[row]),
    ];
    if (raised.isNotEmpty) {
      _source.updateMessages(raised, reason: 'outbox-raised');
    }
  }

  /// The outbox's `onStatusChanged`.
  void onStatusChanged(OutgoingMessage message) {
    if (_$disposed) return;
    _$statuses[message.clientMessageId] = message.status;
    _changed();
    switch (message.status) {
      case OutgoingStatus$Sent():
        _tellPhase(message, OutboxSendPhase.sent);
      case OutgoingStatus$Failed():
        _tellPhase(message, OutboxSendPhase.failed);
      case OutgoingStatus$Preparing() ||
          OutgoingStatus$Uploading() ||
          OutgoingStatus$Publishing() ||
          OutgoingStatus$Cancelled():
        break;
    }
  }

  void _tellPhase(OutgoingMessage message, OutboxSendPhase phase) {
    for (final listener in _$sendPhase.snapshot) {
      listener(message, phase);
    }
  }

  /// The outbox's `onItemDropped`: the row shows the items left.
  void onItemDropped(OutgoingItemDropped dropped) {
    if (_gone) return;
    final OutgoingItemDropped(:message, :item) = dropped;
    if (_source.getMessage(message.position) case final row?) {
      _source.updateMessage(
        _identified(_rows.withoutItem(row, item.id), message.clientMessageId),
        reason: 'outbox-item-dropped',
      );
    }
  }

  /// The outbox's `onCancelled`.
  void onCancelled(OutgoingCancelled cancelled) {
    if (_gone) return;
    final OutgoingCancelled(:message, :rowRemoved) = cancelled;
    _$statuses.remove(message.clientMessageId);
    _$atBottomAtSend.remove(message.clientMessageId);
    _changed();
    if (!rowRemoved) _remove([message.position], 'outbox-cancelled');
  }

  /// The outbox's `onStoredAfterCancel`: the copy the server stored of a
  /// cancelled message is deleted for everyone, and shows no row meanwhile.
  void onStoredAfterCancel(OutgoingStoredAfterCancel stored) {
    if (_gone) return;
    if (stored.serverMessageId case final id?) {
      _actions.put(
        chatId,
        ChatAction.delete(EditTarget.sent(id), forEveryone: true),
      );
      _hidePendingDeletes();
    }
  }

  /// The `onSettled` of the outbox's edits, for this chat's.
  void onEditSettled(EditSettlement<E> settlement) {
    if (_gone) return;
    final id = _rowIdOf(settlement.pending.target);
    switch (settlement) {
      case EditSettlement$Applied(:final pending) when id != null:
        _show(id, pending.edit, base: pending.base);
        // The server holds it now: a cached history may keep it.
        if (_source case final CachedChatHistory cached) {
          cached.rememberMessages([?cached.getMessage(id)]);
        }
      case EditSettlement$Rejected(:final pending) ||
              EditSettlement$Cancelled(:final pending)
          when id != null:
        _show(id, pending.base);
      case _:
        break;
    }
    _changed();
    for (final listener in _$editSettled.snapshot) {
      listener(settlement);
    }
  }

  /// The `onSettled` of the outbox's actions, for this chat's: an applied
  /// delete takes the row, if one is left, and its ids; a refusal is silent.
  void onActionSettled(ActionSettlement settlement) {
    if (_gone) return;
    if (settlement case ActionSettlement$Applied(
      pending: PendingAction(action: ChatAction$Delete(:final message)),
    )) {
      if (_rowIdOf(message) case final id?) {
        _remove([id], 'delete');
        _forget(id);
      }
    }
  }

  // --- Diagnostics and the end -----------------------------------------------

  void _reportPlaced(int serverId, int id, String why) =>
      ChatDiagnostics.current.emit(
        ChatEventLevel.debug,
        ChatEventCategory.outbox,
        OutboxOp.storedPlaced,
        correlation: ChatCorrelation(chatId: chatId, scrollId: '$id'),
        fields: () => {'why': why, 'serverMessageId': serverId},
      );

  void _reportFailure(
    OutboxOp op,
    Object error, [
    Map<String, Object> fields = const {},
  ]) => ChatDiagnostics.current.emit(
    ChatEventLevel.error,
    ChatEventCategory.outbox,
    op,
    correlation: ChatCorrelation(chatId: chatId),
    // The type only: a host's error may carry content.
    fields: () => {
      'errorType': ChatEvent.clip('${error.runtimeType}'),
      ...fields,
    },
  );

  /// Stops following the chat and tells no listener anything more; the jobs
  /// run on in the engine. Idempotent. See the class for the order.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$stopSync?.call();
    _$stopSync = null;
    if (_$followsData) _source.removeDataListener(_onData);
    _$capabilities.clear();
    _$sendPhase.clear();
    _$denied.clear();
    _$editSettled.clear();
    _$readElsewhere.clear();
    _$historyStale.clear();
    _$reacted.clear();
    _$opened.clear();
    _$revision.dispose();
  }
}

/// The listeners of one kind: each held once, told over a snapshot so one
/// may leave while it is told.
final class _Listeners<F extends Function> {
  final List<F> _$held = [];

  List<F> get snapshot => List.of(_$held, growable: false);

  void add(F listener) {
    if (!_$held.contains(listener)) _$held.add(listener);
  }

  void remove(F listener) => _$held.remove(listener);

  void clear() => _$held.clear();
}
