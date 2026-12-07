import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:l/l.dart';

/// One chat of the demo account, as the update log lists it before the
/// server stores a message of it: its title, its kind, and the newest
/// message of the history the client shipped with.
@foundation.immutable
final class DemoSyncChat {
  /// The chat [id], called [title], of [kind]; its shipped history ends
  /// with a message shown as [preview], sent at [date].
  const DemoSyncChat({
    required this.id,
    required this.title,
    required this.preview,
    required this.date,
    this.kind = ChatKind.direct,
  });

  /// The chat's id, as the server and the outbox name it.
  final String id;

  /// Its title.
  final String title;

  /// What kind of chat it is.
  final ChatKind kind;

  /// The newest shipped message as one line.
  final String preview;

  /// When the newest shipped message was sent.
  final DateTime date;
}

/// The demo server's side of account sync: one user's update log, written
/// from every change the in-process [DemoChatServer] makes, with its live
/// feed and its chat list ([SyncSource]).
///
/// ## The log
///
/// Each server change is one batch of one update, one cursor step:
///
/// | Server change | Update |
/// | --- | --- |
/// | a message stored (a send, a peer's) | `newMessage`, the user's own with its client message id, and the chat's unread count after it |
/// | a stored message edited | `editMessage` |
/// | messages deleted | `deleteMessages`, with the new top when the top went, and the unread count after |
/// | a peer read the chat | `readOutbox` |
/// | the user read the chat (a read mark of theirs) | `readInbox`, with what is still unread |
///
/// An edit of the shipped history is not in the log: the server holds no
/// row of it, and the chat applies it from the changes the server keeps.
///
/// The server's counters are the log's: an incoming message the server
/// stores above the user's read mark is unread; the shipped history is
/// read. The read marks and the cursor outlive the app ([load] over a
/// store); the updates themselves last the run, so a device whose cursor
/// is older than this run's start is answered too long, as a log purged up
/// to there would answer it.
///
/// ## The live feed
///
/// Up while the server can be reached ([reachable]) and the feed is not
/// lost ([feedLost], the debug "send while away", as a socket that died in
/// the background). A batch appended while it is down never arrives; when
/// it comes back every listener hears it resubscribed, which is the
/// engine's reconnect.
///
/// Requests take [latency] (so Updating shows) and throw [SyncUnreachable]
/// while the server cannot be reached.
final class DemoUpdateLog implements SyncSource {
  DemoUpdateLog._({
    required DemoChatServer server,
    required List<DemoSyncChat> chats,
    required this.user,
    required this.shippedCount,
    required foundation.ValueListenable<bool>? reachable,
    required KeyValueStore? store,
    required this.latency,
    required DateTime Function() now,
    required int pts,
    required Map<String, int> readMarks,
  }) : _server = server,
       _chats = {for (final chat in chats) chat.id: chat},
       _reachable = reachable,
       _store = store,
       _now = now,
       _$pts = pts,
       _$horizon = pts,
       _$readMarks = readMarks {
    _$subscription = server.changes.listen(_onChange);
    _$feedUp = _feedUpNow();
    reachable?.addListener(_followFeed);
    for (final chat in _chats.keys) {
      _$tops[chat] = _summaryOf(chat).topMessage?.id;
    }
  }

  /// A log over [server] for [user], listing [chats], whose cursor and read
  /// marks [store] keeps (none kept without one). Each chat's shipped
  /// history holds [shippedCount] messages: a chat the server has not
  /// opened yet opens with its counter after them.
  static Future<DemoUpdateLog> load({
    required DemoChatServer server,
    required List<DemoSyncChat> chats,
    required String user,
    required int shippedCount,
    foundation.ValueListenable<bool>? reachable,
    KeyValueStore? store,
    Duration latency = defaultLatency,
    DateTime Function() now = DateTime.now,
  }) async {
    var pts = 0;
    var readMarks = <String, int>{};
    if (store != null) {
      if (await store.read(namespace, _stateKey) case StoredValue(
        version: _stateVersion,
        :final value,
      )) {
        switch (jsonDecode(value)) {
          case {
            'pts': final int stored,
            'read': final Map<String, Object?> read,
          }:
            pts = stored;
            readMarks = {
              for (final MapEntry(:key, :value) in read.entries)
                if (value case final int mark) key: mark,
            };
          case _:
            l.w('The demo update log state did not decode; starting over');
        }
      }
    }
    return DemoUpdateLog._(
      server: server,
      chats: chats,
      user: user,
      shippedCount: shippedCount,
      reachable: reachable,
      store: store,
      latency: latency,
      now: now,
      pts: pts,
      readMarks: readMarks,
    );
  }

  /// The store namespace a [load]ed log keeps its cursor and read marks
  /// under.
  static const String namespace = 'demo_sync';
  static const String _stateKey = 'state';
  static const int _stateVersion = 1;

  /// The [latency] unless given.
  static const Duration defaultLatency = Duration(milliseconds: 250);

  /// How many updates one difference lists before it answers a slice.
  static const int sliceLimit = 100;

  final DemoChatServer _server;
  final Map<String, DemoSyncChat> _chats;
  final foundation.ValueListenable<bool>? _reachable;
  final KeyValueStore? _store;
  final DateTime Function() _now;

  /// The user the log is of: their messages are outgoing.
  final String user;

  /// How many messages each chat's shipped history holds.
  final int shippedCount;

  /// How long each request takes.
  final Duration latency;

  late final StreamSubscription<DemoServerChange> _$subscription;
  final List<({SyncUpdate update, int pts, DateTime date})> _$log = [];
  int _$pts;
  final int _$horizon;
  final Map<String, int> _$readMarks;
  final Map<String, int?> _$tops = {};
  final List<_Listener> _$listeners = [];
  bool _$lost = false;
  late bool _$feedUp;
  bool _$disposed = false;
  Future<void> _$written = Future.value();

  /// The chats of the account, in the order they were listed.
  Iterable<DemoSyncChat> get directory => _chats.values;

  /// Whether the server can be reached now.
  bool get reachable => _reachable?.value ?? true;

  /// The cursor of the newest update.
  int get pts => _$pts;

  // --- The live feed ----------------------------------------------------------

  /// The live feed died (a socket lost in the background): batches stop
  /// arriving until [feedBack].
  void feedLost() {
    _$lost = true;
    _followFeed();
  }

  /// The live feed is back: every listener hears it resubscribed when it
  /// was down.
  void feedBack() {
    _$lost = false;
    _followFeed();
  }

  bool _feedUpNow() => reachable && !_$lost;

  void _followFeed() {
    if (_$disposed) return;
    final up = _feedUpNow();
    if (up == _$feedUp) return;
    _$feedUp = up;
    if (!up) return;
    for (final listener in List.of(_$listeners)) {
      if (!listener.stopped) listener.onResubscribed();
    }
  }

  // --- Writing the log ----------------------------------------------------------

  /// A peer posts [body] to [chatId], opening the chat on the server first
  /// when it is not open yet (its counter after the shipped history).
  DemoServerMessage postPeer(String chatId, {required String body}) {
    if (!_server.isOpen(chatId)) _server.open(chatId, nextId: shippedCount);
    return _server.postPeer(chatId, body: body);
  }

  void _onChange(DemoServerChange change) {
    // A chat the account does not list (the demo's lone chat) is still in
    // the log: an open chat follows its own changes, and the list leaves it
    // out (asked by id, the server answers none).
    if (_$disposed) return;
    final chat = CachedChatId(change.chatId);
    final update = switch (change) {
      DemoServerChange$Stored(:final chatId, :final message) => _newMessage(
        chatId,
        message,
      ),
      DemoServerChange$Edited(:final message) => SyncUpdate.editMessage(
        chat,
        _rowOf(message),
        preview: _previewOf(message),
      ),
      DemoServerChange$Deleted(:final chatId, :final ids) => _deleted(
        chatId,
        ids,
      ),
      DemoServerChange$PeerRead(:final upTo) => SyncUpdate.readOutbox(
        chat,
        maxId: upTo,
      ),
      DemoServerChange$UserRead(:final chatId, :final upTo) => _userRead(
        chatId,
        upTo,
      ),
    };
    if (update != null) _append(update);
  }

  SyncUpdate _newMessage(String chatId, DemoServerMessage message) {
    final outgoing = message.sender == user;
    _$tops[chatId] = message.id;
    return SyncUpdate.newMessage(
      CachedChatId(chatId),
      _rowOf(message),
      preview: _previewOf(message),
      outgoing: outgoing,
      clientMessageId: outgoing ? message.clientMessageId : null,
      unreadCount: _unreadOf(chatId),
    );
  }

  SyncUpdate _deleted(String chatId, List<int> ids) {
    if (!_chats.containsKey(chatId)) {
      return SyncUpdate.deleteMessages(CachedChatId(chatId), ids);
    }
    final summary = _summaryOf(chatId);
    final top = summary.topMessage;
    final topChanged = top?.id != _$tops[chatId];
    _$tops[chatId] = top?.id;
    return SyncUpdate.deleteMessages(
      CachedChatId(chatId),
      ids,
      topChanged: topChanged,
      newTop: topChanged ? top : null,
      unreadCount: summary.unreadCount,
    );
  }

  SyncUpdate? _userRead(String chatId, int upTo) {
    if (upTo <= _readMarkOf(chatId)) return null;
    _$readMarks[chatId] = upTo;
    _persist();
    return SyncUpdate.readInbox(
      CachedChatId(chatId),
      maxId: upTo,
      stillUnread: _unreadOf(chatId),
    );
  }

  void _append(SyncUpdate update) {
    final date = _now().toUtc();
    final pts = ++_$pts;
    _$log.add((update: update, pts: pts, date: date));
    _persist();
    if (!_$feedUp) return;
    final batch = UpdateBatch([update], pts: pts, ptsCount: 1, date: date);
    for (final listener in List.of(_$listeners)) {
      if (!listener.stopped) listener.onBatch(batch);
    }
  }

  void _persist() {
    final store = _store;
    if (store == null || _$disposed) return;
    final value = StoredValue(
      jsonEncode({'pts': _$pts, 'read': _$readMarks}),
      version: _stateVersion,
    );
    // Each write waits for the one before it; a failed one loses this
    // change for the next run only.
    _$written = _$written
        .then((_) => store.write(namespace, _stateKey, value))
        .onError<Object>(
          (error, stack) =>
              l.w('The demo update log was not kept: $error', stack),
        );
  }

  // --- The server's view of a chat --------------------------------------------

  int _readMarkOf(String chatId) => _$readMarks[chatId] ?? shippedCount - 1;

  int _unreadOf(String chatId) {
    final mark = _readMarkOf(chatId);
    return _server
        .history(chatId)
        .where((message) => message.sender != user && message.id > mark)
        .length;
  }

  ChatSummary _summaryOf(String chatId) {
    final chat = _chats[chatId]!;
    final newest = switch (_server.history(chatId)) {
      [] => null,
      final history => history.last,
    };
    return ChatSummary(
      chat: CachedChatId(chatId),
      title: chat.title,
      kind: chat.kind,
      topMessage: switch (newest) {
        final message? => ChatTopMessage(
          id: message.id,
          sender: message.sender,
          date: message.sentAt,
          preview: _previewOf(message),
          outgoing: message.sender == user,
        ),
        null when shippedCount > 0 => ChatTopMessage(
          id: shippedCount - 1,
          sender: '',
          date: chat.date,
          preview: chat.preview,
          outgoing: false,
        ),
        null => null,
      },
      unreadCount: _unreadOf(chatId),
      readInboxMaxId: switch (_readMarkOf(chatId)) {
        < 0 => 0,
        final mark => mark,
      },
      readOutboxMaxId: switch (_server.isOpen(chatId)) {
        true => _server.readUpTo(chatId).value ?? 0,
        false => 0,
      },
    );
  }

  static CachedMessage _rowOf(DemoServerMessage message) => CachedMessage(
    id: message.id,
    sender: message.sender,
    createdAt: message.sentAt,
    updatedAt: message.editedAt ?? message.sentAt,
    body: jsonEncode(const DemoServerMessageCodec().encode(message)),
  );

  static String _previewOf(DemoServerMessage message) {
    final line = message.body.trim().split('\n').first.trim();
    if (line.isNotEmpty) return line;
    return message.media.isEmpty ? '' : 'Media';
  }

  // --- SyncSource -------------------------------------------------------------

  SyncState get _current => SyncState(pts: _$pts, date: _now().toUtc());

  @override
  Future<SyncState> state() async {
    await _request();
    return _current;
  }

  @override
  Future<Difference> difference(SyncState from, {int? limit}) async {
    await _request();
    // A cursor ahead of the log (a run that kept its cursor but not its
    // updates) or older than this run's start: the log cannot list what
    // the device missed.
    if (from.pts > _$pts || from.pts < _$horizon) {
      return Difference.tooLong(_current);
    }
    final pending = [
      for (final entry in _$log)
        if (entry.pts > from.pts) entry,
    ];
    if (pending.isEmpty) return Difference.empty(_current);
    if (limit case final limit? when pending.length > limit) {
      return Difference.tooLong(_current);
    }
    if (pending.length > sliceLimit) {
      final part = pending.take(sliceLimit).toList();
      return Difference.slice([
        for (final entry in part) entry.update,
      ], SyncState(pts: part.last.pts, date: part.last.date));
    }
    return Difference.complete([
      for (final entry in pending) entry.update,
    ], _current);
  }

  @override
  Future<ChatListPage> chats({required int limit, PageToken? after}) async {
    await _request();
    final all = [for (final chat in _chats.keys) _summaryOf(chat)]
      ..sort(ChatSummary.compare);
    final start = switch (after) {
      final token? => int.tryParse(token.value) ?? 0,
      null => 0,
    };
    final end = start + limit;
    return ChatListPage(
      all.sublist(start.clamp(0, all.length), end.clamp(0, all.length)),
      next: end < all.length ? PageToken('$end') : null,
    );
  }

  @override
  Future<List<ChatSummary>> chatsById(Iterable<CachedChatId> ids) async {
    await _request();
    return [
      for (final id in ids.toSet())
        if (_chats.containsKey(id.value)) _summaryOf(id.value),
    ];
  }

  @override
  void Function() listen({
    required void Function(UpdateBatch batch) onBatch,
    required void Function() onResubscribed,
  }) {
    final listener = _Listener(onBatch, onResubscribed);
    _$listeners.add(listener);
    return () {
      listener.stopped = true;
      _$listeners.remove(listener);
    };
  }

  Future<void> _request() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (!reachable) throw const SyncUnreachable('demo: the server is cut off');
  }

  /// Stops hearing the server and drops the listeners. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _reachable?.removeListener(_followFeed);
    unawaited(_$subscription.cancel());
    for (final listener in _$listeners) {
      listener.stopped = true;
    }
    _$listeners.clear();
  }
}

final class _Listener {
  _Listener(this.onBatch, this.onResubscribed);

  final void Function(UpdateBatch batch) onBatch;
  final void Function() onResubscribed;
  bool stopped = false;
}
