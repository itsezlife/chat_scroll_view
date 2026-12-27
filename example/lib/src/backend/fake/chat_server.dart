import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/backend/fake/chat_seeds.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_change.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_history.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_library.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_log.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_marks.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_move.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_people.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_reactions.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rights.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_send.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/backend/reaction_refusal.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:l/l.dart';

/// The demo's chat server, in the process, over the account it was made with:
/// one sequential id counter per chat that accepts a send only at its proposed
/// id when that id is the next one (accept-if-next), and peers whose messages
/// it posts.
///
/// What it was made with is its own: whoever wants something of it asks, and
/// what the app asks goes the way of [requests].
///
/// Every message it stores goes to the chat's [deliveries], the author's
/// own as its echo (with its client message id), after [deliveryDelay].
/// The same client message id sent again answers the stored message: the
/// server is idempotent by it.
///
/// [script] arms one event for the chat's next send ([ChatServerScript]);
/// each played event reports `outbox` / `fakeServer`. A peer reads what the
/// user sent [readDelay] after it is stored ([readUpTo], the second check);
/// null leaves it unread until [markRead].
///
/// Example only: it keeps its rows in memory, in their stored form
/// ([ChatServerMessageCodec]). Made by [load] over a [KeyValueStore], it
/// keeps every chat there too (as [ChatServerStateCodec] writes it), so its
/// history outlives the app's run as a real server's does: what the user
/// sent is still there after a restart, under the same ids.
final class ChatServer$Fake {
  /// A server of the account [seed], kept in memory only.
  ChatServer$Fake({
    required AccountSeed seed,
    this.deliveryDelay = Duration.zero,
    this.peerDelay = const Duration(milliseconds: 400),
    this.readDelay,
    this.answerHold = defaultAnswerHold,
    DateTime Function() now = DateTime.now,
  }) : _seed = seed,
       _now = now,
       _storage = null,
       seededAt = now().toUtc(),
       clockOffset = ValueNotifier(Duration.zero);

  ChatServer$Fake._stored(
    KeyValueStore store,
    Map<ChatId, ChatServerLog> logs, {
    required AccountSeed seed,
    required Iterable<ChatId> removed,
    required this.deliveryDelay,
    required this.peerDelay,
    required this.readDelay,
    required this.answerHold,
    required this.seededAt,
    required Duration offset,
    required DateTime Function() now,
  }) : _seed = seed,
       _now = now,
       _storage = store,
       clockOffset = ValueNotifier(offset) {
    for (final MapEntry(:key, :value) in logs.entries) {
      _$chats[key] = _ChatLog.of(key, value, messageCodec);
    }
    _$removed.addAll(removed);
    clockOffset.addListener(_persistOffset);
  }

  /// A server over [seed] whose chats are the ones [store] keeps, written
  /// back there on each change. A value of another version, or one that does
  /// not decode, starts it with no chats (reported as `outbox` /
  /// `fakeServer`, event `stateUnreadable`).
  static Future<ChatServer$Fake> load(
    KeyValueStore store, {
    required AccountSeed seed,
    Duration deliveryDelay = Duration.zero,
    Duration peerDelay = const Duration(milliseconds: 400),
    Duration? readDelay,
    Duration answerHold = defaultAnswerHold,
    DateTime Function() now = DateTime.now,
  }) async {
    var offset = Duration.zero;
    if (await store.read(namespace, _offsetKey) case StoredValue(
      version: _offsetVersion,
      :final value,
    )) {
      offset = Duration(microseconds: int.tryParse(value) ?? 0);
    }
    var logs = const <ChatId, ChatServerLog>{};
    final stored = await store.read(namespace, _stateKey);
    if (stored != null) {
      try {
        if (stored.version != ChatServerStateCodec.version) {
          throw FormatException('Unknown version ${stored.version}');
        }
        logs = ChatServerStateCodec(
          messages: _$codecOf(seed),
        ).decode(stored.value);
      } on FormatException {
        ChatDiagnostics.current.emit(
          ChatEventLevel.warning,
          ChatEventCategory.outbox,
          ChatServerOp.fakeServer,
          fields: () => {'event': 'stateUnreadable'},
        );
      }
    }
    final kept = switch (await store.read(namespace, _seededKey)) {
      StoredValue(version: _seededVersion, :final value) => int.tryParse(value),
      _ => null,
    };
    final seededAt = switch (kept) {
      final micros? => DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true),
      null => _seedTimeOf(logs, now().toUtc()),
    };
    if (kept == null) {
      try {
        await store.write(
          namespace,
          _seededKey,
          StoredValue(
            '${seededAt.microsecondsSinceEpoch}',
            version: _seededVersion,
          ),
        );
      } on Object catch (error, stack) {
        l.w('The time the demo chats start at was not kept: $error', stack);
      }
    }
    return ChatServer$Fake._stored(
      store,
      logs,
      seed: seed,
      removed: await _removedIn(store),
      seededAt: seededAt,
      deliveryDelay: deliveryDelay,
      peerDelay: peerDelay,
      readDelay: readDelay,
      answerHold: answerHold,
      offset: offset,
      now: now,
    );
  }

  // The chats an earlier run took the user out of; none where they were not
  // kept, or do not read.
  static Future<List<ChatId>> _removedIn(KeyValueStore store) async {
    final kept = await store.read(namespace, _removedKey);
    if (kept == null || kept.version != _removedVersion) return const [];
    try {
      return [
        if (jsonDecode(kept.value) case final List<Object?> chats)
          for (final chat in chats)
            if (chat case final String chat) ChatId(chat),
      ];
    } on FormatException catch (error) {
      l.w('The chats the user is out of were not read: ${error.message}');
      return const [];
    }
  }

  // The start of a server that has not kept one yet: now, or for one an
  // earlier build filled, no later than its first message, so the history the
  // chats start with stays before what was sent into them.
  static DateTime _seedTimeOf(Map<ChatId, ChatServerLog> logs, DateTime now) =>
      logs.values
          .expand((log) => log.messages)
          .map((message) => message.sentAt)
          .fold(now, (first, at) => at.isBefore(first) ? at : first);

  /// The store namespace a [load]ed server keeps its chats under.
  static const String namespace = 'demo_server';
  static const String _stateKey = 'chats';
  static const String _offsetKey = 'clockOffset';
  static const int _offsetVersion = 1;
  static const String _seededKey = 'seededAt';
  static const int _seededVersion = 1;
  static const String _removedKey = 'removed';
  static const int _removedVersion = 1;

  final AccountSeed _seed;

  /// Which account the server keeps.
  String get account => _seed.account;

  /// The account's user, whom the app signs in as.
  SelfUser get self => _seed.self;

  /// The terms the server gives its rights on.
  ChatServerTerms get terms => _seed.terms;

  /// The chats of the account's list, newest first, as the server starts with
  /// them.
  Iterable<ChatServerChat> get chats => _seed.listed.map(ChatServerChat.new);

  /// The people who act in [chatId] beside the user, in order.
  List<ChatServerPerson> actorsIn(ChatId chatId) => [
    for (final person in _seed.actorsIn(chatId)) ChatServerPerson(person),
  ];

  /// How many members [chatId] has; null where it is not counted.
  int? memberCountOf(ChatId chatId) => _seed.chat(chatId)?.memberCount;

  /// Whom and what a message may name.
  late final ChatServerPeople people = ChatServerPeople(this, _seed);

  /// The packs the server keeps.
  late final ChatServerLibrary library = ChatServerLibrary(
    packs: _seed.packs,
    content: _seed.content,
    files: _seed.files,
    requests: requests,
  );

  /// The messages of the chats: what they start with, dated [seededAt], and
  /// what came after.
  late final ChatServerHistory messages = ChatServerHistory(
    this,
    ChatSeeds(_seed.histories, at: seededAt),
  );

  /// The stored form of the server's messages.
  late final ChatServerMessageCodec messageCodec = _$codecOf(_seed);

  /// The body of a cached row the account's update log carries.
  late final ChatServerBody bodies = ChatServerBody(messageCodec);

  static ChatServerMessageCodec _$codecOf(AccountSeed seed) =>
      ChatServerMessageCodec(legacySenders: seed.legacySenders);

  /// When the chats' first messages, the ones they start with, were sent. A
  /// [load]ed server keeps it across runs.
  final DateTime seededAt;

  /// How far the server's clock is from the device's (debug): every date
  /// the server stores or answers with is the device's time moved by it, so
  /// a device check can see the outgoing rows take the server's time. Zero
  /// unless set; a [load]ed server keeps it across runs, so a clock the app
  /// has not synced yet (a fresh start) can meet a server behind it.
  final ValueNotifier<Duration> clockOffset;

  /// How long a send waits under [ChatServerScript.holdAnswer].
  final Duration answerHold;

  /// The [answerHold] unless given: long enough to send the app to the
  /// background, or cut the network, while the answer is out.
  static const Duration defaultAnswerHold = Duration(seconds: 20);

  /// The server's time now: the device's, moved by [clockOffset], in UTC.
  DateTime _serverNow() => _now().toUtc().add(clockOffset.value);

  void _persistOffset() {
    _write(
      _offsetKey,
      StoredValue(
        '${clockOffset.value.inMicroseconds}',
        version: _offsetVersion,
      ),
    );
  }

  // Keeps [value] under [key], after the writes before it; nothing without a
  // store. A failed write loses this change for the next run only.
  void _write(String key, StoredValue value) {
    final store = _storage;
    if (store == null || _$disposed) return;
    _$written = _$written
        .then((_) => store.write(namespace, key, value))
        .onError<Object>(
          (error, stack) => l.w('The demo server was not kept: $error', stack),
        );
  }

  final KeyValueStore? _storage;

  // Each write waits for the one before it, so the store ends with the
  // latest state whatever order the platform would finish them in.
  Future<void> _$written = Future.value();

  /// How long a stored message takes to reach the chat's clients.
  final Duration deliveryDelay;

  /// How long after a send starts uploading an armed peer posts.
  final Duration peerDelay;

  /// How long after the user's message is stored a peer reads it, and after
  /// that hears its voice or sees its round video.
  final Duration? readDelay;

  /// The [readDelay] the app runs with: a peer reads a moment after the
  /// message is stored, so the second check follows the first as in a live
  /// chat. The marks of a chat with oneself or of a channel do not read it.
  static const Duration peerReadDelay = Duration(seconds: 2);

  /// The name a peer's messages show, whoever of the chat's people sent them.
  static const String peerName = 'Peer';

  /// Hears that a peer will post into a chat [peerDelay] from now (the
  /// armed peer of [ChatServerScript.peer]): the demo's presence has the
  /// peer type meanwhile.
  void Function(ChatId chatId)? onPeerWillPost;

  /// Answers which emoji a message may be answered with, the same for every
  /// chat.
  Future<AvailableReactions> availableReactions() => requests.answer(
    ChatServerRequest.availableReactions,
    () => _seed.reactions,
  );

  static const String _rejectedCode = 'demo.rejected';

  final DateTime Function() _now;
  final Map<ChatId, _ChatLog> _$chats = {};
  bool _$disposed = false;

  /// Opens [chatId] with its counter at [nextId], the id after the history
  /// the client already holds; a chat already open keeps its counter.
  void open(ChatId chatId, {required int nextId}) {
    if (_$chats.containsKey(chatId)) return;
    _$chats[chatId] = _ChatLog(chatId, nextId, messageCodec);
    _persist();
  }

  /// Moves what each chat stores after the messages the chat starts with, where
  /// this build starts it with more of them than the build that stored it
  /// ([ChatServerMove]), and answers the moves made, by chat.
  ///
  /// Called as the account opens on the server, before anything reads a chat.
  /// A chat whose history cannot be read stays as it is until the next run,
  /// and one the account does not have always: the server knows of no history
  /// it starts with.
  Future<Map<ChatId, ChatServerMove>> moveAfterHistories() async {
    final moves = <ChatId, ChatServerMove>{};
    for (final chatId in [..._$chats.keys]) {
      if (_seed.chat(chatId) == null) continue;
      final int count;
      try {
        count = (await messages.listed(chatId)).count;
      } on Object catch (error, stack) {
        l.w('The history $chatId starts with was not read: $error', stack);
        continue;
      }
      final chat = _$chats[chatId];
      if (chat == null || _$disposed) continue;
      final log = chat.toLog();
      final move = ChatServerMove.of(log, count: count);
      if (move == null) continue;
      _$chats[chatId] = _ChatLog.of(chatId, move.apply(log), messageCodec);
      chat.close();
      moves[chatId] = move;
    }
    if (moves.isNotEmpty) _persist();
    return moves;
  }

  /// The chats open on the server.
  Iterable<ChatId> get chatIds => _$chats.keys;

  /// Whether [chatId] is open on the server.
  bool isOpen(ChatId chatId) => _$chats.containsKey(chatId);

  /// The message [chatId] stores at [id], or null when it stores none
  /// there (or the chat is not open).
  ChatServerMessage? messageAt(ChatId chatId, int id) =>
      switch (_$chats[chatId]) {
        final chat? when chat.rows.containsKey(id) => chat.message(id),
        _ => null,
      };

  /// The media the server keeps of the message [id] of [chatId], stored or of
  /// the client's shipped history, in the form the client sent it, by item id.
  Map<String, Map<String, Object?>> storedMediaOf(ChatId chatId, int id) =>
      switch (messageAt(chatId, id)) {
        final message? => message.media,
        null => switch (_$chats[chatId]?.changes.all[id]) {
          HistoryChange$Revised(:final media) => media,
          _ => const {},
        },
      };

  /// Every change the server makes to a chat from now on, as it makes it
  /// (synchronously, so a listener sees them in the server's order): what
  /// the account's update log is written from.
  Stream<ChatServerChange> get changes => _$changes.stream;

  final StreamController<ChatServerChange> _$changes =
      StreamController.broadcast(sync: true);

  void _changed(ChatServerChange change) {
    switch (change) {
      case ChatServerChange$Stored(:final message) ||
          ChatServerChange$Edited(:final message):
        _$journal.add((chat: change.chatId, id: message.id));
      // Whether it was opened is a message's own part, as its reactions are:
      // the row did not change, but a device behind reads it again to have it.
      case ChatServerChange$Deleted(:final ids) ||
          ChatServerChange$ContentOpened(:final ids):
        for (final id in ids) {
          _$journal.add((chat: change.chatId, id: id));
        }
      case ChatServerChange$Reacted(:final id):
        _$journal.add((chat: change.chatId, id: id));
      case ChatServerChange$PeerRead() ||
          ChatServerChange$UserRead() ||
          ChatServerChange$Facts() ||
          ChatServerChange$Removed():
        break;
    }
    if (!_$changes.isClosed) _$changes.add(change);
  }

  // Which messages changed in this run, in order. A cursor names a place in
  // it, and the run: an earlier run's list is gone.
  final List<({ChatId chat, int id})> _$journal = [];
  late final String _run = '${_now().microsecondsSinceEpoch}';

  /// The place in the server's list of changes after the last one.
  String get changesCursor => '$_run.${_$journal.length}';

  /// The ids of the messages of [chatId] stored, edited or deleted since
  /// [cursor], each once; null when the server cannot say: no cursor, or one
  /// of an earlier run.
  Set<int>? changedSince(ChatId chatId, String? cursor) {
    final from = switch (cursor?.split('.')) {
      [final run, final at] when run == _run => int.tryParse(at),
      _ => null,
    };
    if (from == null || from < 0 || from > _$journal.length) return null;
    return {
      for (final change in _$journal.skip(from))
        if (change.chat == chatId) change.id,
    };
  }

  /// The way of the app's requests to this server.
  final ChatServerRequests requests = ChatServerRequests();

  /// Answers what the server says of [chatId] beside its messages, through
  /// [requests]. One the account does not have is answered with the terms of
  /// every chat; one the user was taken out of is refused ([notAMember]).
  Future<ChatFacts> chatFacts(ChatId chatId) =>
      requests.answer(ChatServerRequest.chatFacts, () {
        _checkMember(chatId);
        return _factsOf(chatId);
      });

  /// What the user may do in [chatId], as the server tells it with the chat's
  /// summary: the rights of [chatFacts].
  ChatRights rightsIn(ChatId chatId) =>
      _factsOf(chatId).rights ?? const ChatRights();

  /// What the server refuses a request with that only a member of the chat may
  /// make.
  static const String notAMember = 'demo.not_a_member';

  // The chats the user is no longer in; a [load]ed server keeps them across
  // runs.
  final Set<ChatId> _$removed = {};

  /// Whether the user is no longer in [chatId]: they left, or were taken out.
  bool isRemovedFrom(ChatId chatId) => _$removed.contains(chatId);

  void _checkMember(ChatId chatId) {
    if (isRemovedFrom(chatId)) throw const ChatServerRefused(notAMember);
  }

  /// Takes the user out of the group or channel [chatId], for good: the
  /// account's devices hear that it is no longer theirs, and what only its
  /// members may ask is refused ([notAMember]). Nothing when they are out of it
  /// already.
  void removeFromChat(ChatId chatId) {
    if (!_$removed.add(chatId)) return;
    _write(
      _removedKey,
      StoredValue(jsonEncode([..._$removed]), version: _removedVersion),
    );
    _changed(ChatServerChange.removed(chatId));
  }

  /// Gives the user [rights] in [chatId] in place of those they had
  /// ([changeChatFacts]).
  void changeRights(ChatId chatId, ChatServerRights rights) =>
      changeChatFacts(chatId, _factsWith(chatId, rights));

  /// Changes what the server says of [chatId] beside its messages: told to
  /// the account's devices, and answered from then on ([chatFacts]).
  void changeChatFacts(ChatId chatId, ChatFacts facts) {
    _$facts[chatId] = facts;
    _changed(ChatServerChange.facts(chatId));
  }

  // The facts changed in this run, by chat.
  final Map<ChatId, ChatFacts> _$facts = {};

  // When the dated bans end: a day after this run's first answer, and the
  // same for every chat and answer.
  late final DateTime _bannedUntil = _serverNow().add(const Duration(days: 1));

  ChatFacts _factsOf(ChatId chatId) =>
      _$facts[chatId] ?? _seededFactsOf(chatId);

  ChatFacts _seededFactsOf(ChatId chatId) {
    final chat = _seed.chat(chatId);
    return _factsWith(chatId, chat?.rights);
  }

  ChatFacts _factsWith(ChatId chatId, ChatServerRights? rights) => ChatFacts(
    rights: ChatServerRights.of(
      rights,
      bannedUntil: _bannedUntil,
      terms: _seed.terms,
    ),
    slowMode: rights?.waitOn(_seed.terms),
    memberCount: memberCountOf(chatId),
    documents: _seed.documents,
  );

  /// Every message [chatId] stores, oldest first: the chat's history as a
  /// client fetches it. Empty for a chat not open.
  List<ChatServerMessage> history(ChatId chatId) => switch (_$chats[chatId]) {
    final chat? => chat.messages,
    null => const [],
  };

  // The whole state, after a change; nothing without a store.
  void _persist() {
    if (_storage == null || _$disposed) return;
    _write(
      _stateKey,
      StoredValue(
        ChatServerStateCodec(messages: messageCodec).encode({
          for (final MapEntry(:key, :value) in _$chats.entries)
            key: value.toLog(),
        }),
        version: ChatServerStateCodec.version,
      ),
    );
  }

  _ChatLog _chat(ChatId chatId) =>
      _$chats[chatId] ??
      (throw StateError('Chat $chatId is not open on the fake server.'));

  /// The id the chat's next message takes.
  int nextIdOf(ChatId chatId) => _chat(chatId).nextId;

  /// Every message stored in [chatId] from now on, as its clients receive
  /// them.
  Stream<ChatServerMessage> deliveries(ChatId chatId) =>
      _chat(chatId).deliveries.stream;

  /// The id up to which a peer has read the chat, or null before any read.
  ValueListenable<int?> readUpTo(ChatId chatId) => _chat(chatId).readUpTo;

  /// Marks the chat read up to [id].
  void markRead(ChatId chatId, int id) {
    final read = _chat(chatId).readUpTo;
    if ((read.value ?? -1) >= id) return;
    read.value = id;
    _persist();
    _changed(ChatServerChange.peerRead(chatId, id));
  }

  /// The user read [chatId] up to [id] (a read mark the user's device
  /// sent): kept by the account's update log, which counts what is still
  /// unread.
  void markReadByUser(ChatId chatId, int id) {
    _chat(chatId);
    _changed(ChatServerChange.userRead(chatId, id));
  }

  /// The deletes and edits [chatId] keeps of the messages it does not store
  /// (the client's shipped history), live: each change recorded later
  /// shows in it.
  HistoryChanges historyChanges(ChatId chatId) => _chat(chatId).changes;

  /// Deletes the messages [ids] of [chatId]: a stored one leaves the chat
  /// (and its client message id is forgotten), one the server does not
  /// store is kept as deleted ([historyChanges]).
  void deleteMessages(ChatId chatId, Iterable<int> ids) {
    final chat = _chat(chatId);
    final deleted = ids.toList();
    for (final id in deleted) {
      chat.reactions.forget(id);
      chat.opened.remove(id);
      if (chat.remove(id)) continue;
      chat.changes.record(id, const HistoryChange.deleted());
    }
    _persist();
    if (deleted.isNotEmpty) _changed(ChatServerChange.deleted(chatId, deleted));
  }

  /// Edits the message [id] of [chatId]: its text becomes [body] when
  /// given, the media items [removedItems] (by their `MediaItemId` string
  /// form) leave it, and each of [media] (by the same form) takes the place of
  /// the item of its id. The date it was sent stays. A stored message changes
  /// in place; one the server does not store keeps the edit in
  /// [historyChanges].
  void editMessage(
    ChatId chatId,
    int id, {
    String? body,
    Set<String> removedItems = const {},
    Map<String, Map<String, Object?>> media = const {},
  }) {
    final chat = _chat(chatId);
    final at = _serverNow();
    if (chat.rows.containsKey(id)) {
      final edited = chat
          .message(id)
          .edited(at: at, body: body, removedItems: removedItems, media: media);
      chat.add(edited);
      _changed(ChatServerChange.edited(chatId, edited));
    } else {
      // The client's shipped history: the server keeps the edit beside it
      // and has no row of it to put in the update log; the chat applies
      // it from the kept changes.
      chat.changes.record(
        id,
        HistoryChange.revised(
          editedAt: at,
          body: body,
          removedItems: removedItems,
          media: media,
        ),
      );
      _$journal.add((chat: chatId, id: id));
    }
    _persist();
  }

  /// Answers a client's edit of message [id] of [chatId] to [body], and to
  /// [media] in the places of the items of those ids, together: true once
  /// applied ([editMessage]); false when it is refused, which a
  /// [ChatServerScript.rejectEdit] armed for the chat makes the next edit.
  /// Applying the same body again changes nothing a client sees, so a
  /// resent edit is applied once in effect.
  ///
  /// Reports `fakeServer` (`rejectEdit`) for a refusal.
  bool applyEdit(
    ChatId chatId,
    int id, {
    required String body,
    Map<String, Map<String, Object?>> media = const {},
  }) {
    final chat = _chat(chatId);
    if (chat.armed == ChatServerScript.rejectEdit) {
      chat.armed = null;
      _report(chatId, ChatServerScript.rejectEdit, null);
      return false;
    }
    editMessage(chatId, id, body: body, media: media);
    return true;
  }

  /// Answers a client's delete of message [id] of [chatId]: true once
  /// applied ([deleteMessages]; a message gone already is applied too, so
  /// a resent delete is applied once in effect); false when it is refused,
  /// which a [ChatServerScript.rejectDelete] armed for the chat makes the
  /// next delete.
  ///
  /// Reports `fakeServer` (`rejectDelete`) for a refusal.
  bool applyDelete(ChatId chatId, int id) {
    final chat = _chat(chatId);
    if (chat.armed == ChatServerScript.rejectDelete) {
      chat.armed = null;
      _report(chatId, ChatServerScript.rejectDelete, null);
      return false;
    }
    deleteMessages(chatId, [id]);
    return true;
  }

  /// The reactions of the message [id] of [chatId], stored or shipped with
  /// the client, as the user is told them; null for none.
  MessageReactions? reactionsOf(ChatId chatId, int id) =>
      _$chats[chatId]?.reactions.pictureOf(id, named: !isAnonymous(chatId));

  /// Who reacted to the message [id] of [chatId], the newest first; nobody
  /// in a chat that does not tell.
  List<Reactor> reactorsOf(ChatId chatId, int id) => isAnonymous(chatId)
      ? const []
      : _$chats[chatId]?.reactions.reactorsOf(id) ?? const [];

  /// The messages of [chatId] with a reaction.
  Iterable<int> reactedIn(ChatId chatId) =>
      _$chats[chatId]?.reactions.messages ?? const [];

  /// How many messages of [chatId] have a reaction the user has not seen.
  int unreadReactionsIn(ChatId chatId) =>
      _$chats[chatId]?.reactions.unreadMessages ?? 0;

  /// Whether [chatId] does not tell who reacted: a channel.
  bool isAnonymous(ChatId chatId) =>
      _seed.chat(chatId)?.kind == ChatDeliveryKind.channel;

  /// The code an armed [ChatServerScript.rejectReaction] refuses with, as the
  /// backend names it.
  String reactionRefusal = ReactionRefusal.notAllowed;

  /// Answers the user's choice of [reactions] on the message [id] of
  /// [chatId], the whole set: null once applied (the same set again changes
  /// nothing, so a resent choice is applied once in effect), else the code
  /// it is refused with (the backend's own slug), which a
  /// [ChatServerScript.rejectReaction] armed for the chat makes the next
  /// choice.
  ///
  /// Reports `fakeServer` (`rejectReaction`) for a refusal.
  String? applyReactions(ChatId chatId, int id, List<Reaction> reactions) {
    final chat = _chat(chatId);
    if (chat.armed == ChatServerScript.rejectReaction) {
      chat.armed = null;
      _report(chatId, ChatServerScript.rejectReaction, null);
      return reactionRefusal;
    }
    if (chat.reactions.choose(
      id,
      _seed.self.id,
      reactions,
      at: _serverNow(),
      mine: true,
    )) {
      _reacted(chatId, id);
    }
    return null;
  }

  /// [user]'s reactions on the message [id] of [chatId] are now [reactions];
  /// a new one is [unread] when the message is the user's own.
  void react(
    ChatId chatId,
    int id, {
    required UserId user,
    required List<Reaction> reactions,
    bool unread = false,
  }) {
    final changed = _chat(
      chatId,
    ).reactions.choose(id, user, reactions, at: _serverNow(), unread: unread);
    if (changed) _reacted(chatId, id);
  }

  /// The oldest message of [chatId] with a reaction the user has not seen;
  /// null for none.
  int? oldestUnreadReactionIn(ChatId chatId) =>
      _$chats[chatId]?.reactions.oldestUnread;

  /// The user saw the reactions of [messages] in [chatId], or every one;
  /// whether one was unread.
  bool seeReactions(ChatId chatId, [Set<int>? messages]) {
    final seen = _$chats[chatId]?.reactions.see(messages) ?? const [];
    for (final id in seen) {
      _reacted(chatId, id);
    }
    return seen.isNotEmpty;
  }

  void _reacted(ChatId chatId, int id) {
    _persist();
    _changed(ChatServerChange.reacted(chatId, id, reactionsOf(chatId, id)));
  }

  /// The user opened [messages] of [chatId]: heard their voice, saw their
  /// round video. Their own ones and those gone or opened already are passed
  /// over; a chat the user is no longer in is refused ([notAMember]).
  void openContent(ChatId chatId, Iterable<int> messages) {
    _checkMember(chatId);
    final chat = _$chats[chatId];
    if (chat == null) return;
    // Only the server's own rows name their sender here; of the shipped
    // history a device tells what the user received.
    _open(chat, [
      for (final id in messages)
        if (chat.holds(id) && messageAt(chatId, id)?.senderId != self.id) id,
    ]);
  }

  /// Someone the user sent the message [id] of [chatId] to opened it. One that
  /// is not the user's changes nothing.
  void peerOpens(ChatId chatId, int id) {
    if (messageAt(chatId, id)?.senderId != self.id) return;
    _open(_chat(chatId), [id]);
  }

  /// Whom the user sent what goes once opened in [chatId] opens all of it.
  void peerOpensOnce(ChatId chatId) => _open(_chat(chatId), [
    for (final message in history(chatId))
      if (message.senderId == self.id &&
          message.media.values.any(
            (item) =>
                ChatServerRows.storedItem(item)?.lifetime.isLimited ?? false,
          ))
        message.id,
  ]);

  void _open(_ChatLog chat, List<int> messages) {
    final fresh = [
      for (final id in {...messages})
        if (!chat.opened.containsKey(id)) id,
    ]..sort();
    if (fresh.isEmpty) return;
    final at = _serverNow();
    for (final id in fresh) {
      chat.opened[id] = at;
    }
    _persist();
    _changed(ChatServerChange.contentOpened(chat.id, fresh, at: at));
  }

  /// Whether the message [id] of [chatId] was opened, as the user is told it.
  bool isContentOpened(ChatId chatId, int id) =>
      _$chats[chatId]?.opened.containsKey(id) ?? false;

  /// The messages of [chatId] that were opened, and when.
  Map<int, DateTime?> openedIn(ChatId chatId) =>
      _$chats[chatId]?.opened ?? const {};

  /// What the server keeps of the message [id] of [chatId] apart from it.
  ChatServerMarks marksOf(ChatId chatId, int id) => (
    reactions: reactionsOf(chatId, id),
    contentOpened: isContentOpened(chatId, id),
    contentOpenedAt: _$chats[chatId]?.opened[id],
  );

  /// The id [chatId] stores the message sent under [clientMessageId] at,
  /// or null when it stores none (not sent yet, or deleted).
  int? idOfClientMessage(ChatId chatId, String clientMessageId) =>
      _chat(chatId).byClientId[clientMessageId];

  /// Arms [script] for the chat's next send; a later arm replaces it.
  void script(ChatId chatId, ChatServerScript script) =>
      _chat(chatId).armed = script;

  /// The script armed for [chatId], if any.
  ChatServerScript? armedOf(ChatId chatId) => _chat(chatId).armed;

  /// A peer posts a message to [chatId] now, the user [from] or else the first
  /// who acts in it ([actorsIn]), with [media] in its stored form; it is
  /// delivered as any other.
  ///
  /// Reports `fakeServer` (`peer`) with the chat alone.
  ChatServerMessage postPeer(
    ChatId chatId, {
    String body = 'A peer replies',
    UserId? from,
    Map<String, Map<String, Object?>> media = const {},
  }) {
    _report(chatId, ChatServerScript.peer, null);
    return _postPeer(chatId, body, from: from, media: media);
  }

  ChatServerMessage _postPeer(
    ChatId chatId,
    String body, {
    UserId? from,
    Map<String, Map<String, Object?>> media = const {},
  }) {
    final message = _storePeer(_chat(chatId), body, from: from, media: media);
    _deliver(chatId, message);
    return message;
  }

  /// A client tells the server a send of [clientMessageId] started
  /// uploading, as a client shows its peers that it is sending media; an
  /// armed peer posts [peerDelay] later.
  void sendStarted(ChatId chatId, String clientMessageId) {
    final chat = _chat(chatId);
    if (chat.armed != ChatServerScript.peer) return;
    chat.armed = null;
    _report(chatId, ChatServerScript.peer, clientMessageId);
    onPeerWillPost?.call(chatId);
    Timer(peerDelay, () {
      if (_$disposed) return;
      _postPeer(chatId, 'A peer replies');
    });
  }

  /// Answers [send], through [requests]; one into a chat the user is no longer
  /// in is refused ([notAMember]).
  Future<ChatServerAnswer> send(ChatServerSend send) =>
      requests.answer(ChatServerRequest.send, () {
        _checkMember(send.chatId);
        return _send(send);
      });

  Future<ChatServerAnswer> _send(ChatServerSend send) async {
    final chat = _chat(send.chatId);
    final cmid = send.clientMessageId;
    // Idempotent by the client message id: an earlier attempt's message is
    // the answer again.
    if (chat.byClientId[cmid] case final id?) {
      return ChatServerAnswer.accepted(
        chat.message(id),
        missing: chat.between(send.proposedId, id),
      );
    }
    final delivered = <ChatServerMessage>[];
    switch (chat.armed) {
      case ChatServerScript.reject:
        chat.armed = null;
        _report(send.chatId, ChatServerScript.reject, cmid);
        return const ChatServerAnswer.rejected(_rejectedCode);
      case ChatServerScript.deny:
        chat.armed = null;
        _report(send.chatId, ChatServerScript.deny, cmid);
        return const ChatServerAnswer.denied();
      case ChatServerScript.reupload when send.itemIds.isNotEmpty:
        chat.armed = null;
        _report(send.chatId, ChatServerScript.reupload, cmid);
        return ChatServerAnswer.reupload(send.itemIds.toSet());
      case ChatServerScript.conflict:
        chat.armed = null;
        _report(send.chatId, ChatServerScript.conflict, cmid);
        // Delivered after the answer: the client learns of it from the
        // conflict first.
        delivered.add(_storePeer(chat, 'A peer was first'));
      case ChatServerScript.replay:
        chat.armed = null;
        _report(send.chatId, ChatServerScript.replay, cmid);
        delivered.add(_storePeer(chat, 'A peer was first'));
        final message = _storeSend(chat, send);
        delivered.add(message);
        _later(send.chatId, delivered);
        return ChatServerAnswer.accepted(
          message,
          missing: chat.between(send.proposedId, message.id),
        );
      case ChatServerScript.holdAnswer:
        chat.armed = null;
        _report(send.chatId, ChatServerScript.holdAnswer, cmid);
        await Future<void>.delayed(answerHold);
        // Sent again while held: the earlier attempt's answer.
        if (chat.byClientId[cmid] case final id?) {
          return ChatServerAnswer.accepted(
            chat.message(id),
            missing: chat.between(send.proposedId, id),
          );
        }
      case ChatServerScript.peer ||
          ChatServerScript.reupload ||
          ChatServerScript.rejectEdit ||
          ChatServerScript.rejectDelete ||
          ChatServerScript.rejectReaction ||
          null:
        break;
    }
    if (send.proposedId case final proposed? when proposed != chat.nextId) {
      _later(send.chatId, delivered);
      return ChatServerAnswer.conflict(
        nextId: chat.nextId,
        missing: chat.between(proposed, chat.nextId),
      );
    }
    final message = _storeSend(chat, send);
    delivered.add(message);
    _later(send.chatId, delivered);
    return ChatServerAnswer.accepted(message);
  }

  ChatServerMessage _storePeer(
    _ChatLog chat,
    String body, {
    UserId? from,
    Map<String, Map<String, Object?>> media = const {},
  }) => _store(
    chat,
    sender: peerName,
    senderId: from ?? _seed.actorsIn(chat.id).firstOrNull?.id,
    body: body,
    media: media,
  );

  // A client is signed in as the account's user, so what it sends is theirs
  // whatever name it shows.
  ChatServerMessage _storeSend(_ChatLog chat, ChatServerSend send) {
    final message = _store(
      chat,
      sender: send.sender,
      senderId: _seed.self.id,
      body: send.body,
      extras: send.extras,
      clientMessageId: send.clientMessageId,
      media: send.media,
    );
    if (readDelay case final delay?) {
      final chatId = send.chatId;
      Timer(delay, () {
        if (_$disposed) return;
        markRead(chatId, message.id);
        // What plays once is opened by a person only, through [peerOpensOnce]:
        // it would be gone before the user looked at it.
        if (!message.media.values.any(_isHeardOrSeen)) return;
        Timer(delay, () {
          if (!_$disposed) peerOpens(chatId, message.id);
        });
      });
    }
    return message;
  }

  // Whether [item], in its stored form, is a voice or a round video that stays
  // after it was opened.
  static bool _isHeardOrSeen(Map<String, Object?> item) =>
      switch (ChatServerRows.storedItem(item)) {
        OutgoingMediaItem(
          kind: MediaItemKind.voice || MediaItemKind.round,
          :final lifetime,
        ) =>
          !lifetime.isLimited,
        _ => false,
      };

  ChatServerMessage _store(
    _ChatLog chat, {
    required String sender,
    required UserId? senderId,
    required String body,
    Map<String, Object?> extras = const {},
    String? clientMessageId,
    Map<String, Map<String, Object?>> media = const {},
  }) {
    final message = ChatServerMessage(
      id: chat.nextId,
      sender: sender,
      senderId: senderId,
      body: body,
      extras: extras,
      clientMessageId: clientMessageId,
      media: media,
      sentAt: _serverNow(),
    );
    chat.add(message);
    _persist();
    _changed(ChatServerChange.stored(chat.id, message));
    return message;
  }

  void _later(ChatId chatId, List<ChatServerMessage> messages) {
    if (messages.isEmpty) return;
    Timer(deliveryDelay, () {
      if (_$disposed) return;
      for (final message in messages) {
        _deliver(chatId, message);
      }
    });
  }

  void _deliver(ChatId chatId, ChatServerMessage message) {
    final chat = _chat(chatId);
    if (!chat.deliveries.isClosed) chat.deliveries.add(message);
  }

  static void _report(
    ChatId chatId,
    ChatServerScript script,
    String? clientMessageId,
  ) => ChatDiagnostics.current.emit(
    ChatEventLevel.debug,
    ChatEventCategory.outbox,
    ChatServerOp.fakeServer,
    correlation: ChatCorrelation(
      chatId: chatId,
      clientMessageId: clientMessageId,
    ),
    fields: () => {'event': script.name},
  );

  /// Whether the server is gone: it answers nothing from then on.
  bool get isDisposed => _$disposed;

  /// Closes every chat's deliveries; pending timers do nothing.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    requests.isCut = () => true;
    unawaited(_$changes.close());
    clockOffset.dispose();
    for (final chat in _$chats.values) {
      chat.close();
    }
  }
}

/// One chat on the fake server: its rows by id, in their stored form.
final class _ChatLog {
  _ChatLog(
    this.id,
    this.nextId,
    this.codec, {
    int? readUpTo,
    HistoryChanges? changes,
    ChatServerReactions? reactions,
    Map<int, DateTime?> opened = const {},
  }) : readUpTo = ValueNotifier(readUpTo),
       changes = changes ?? HistoryChanges(),
       reactions = reactions ?? ChatServerReactions(),
       opened = {...opened};

  /// The chat as [log] kept it.
  factory _ChatLog.of(
    ChatId id,
    ChatServerLog log,
    ChatServerMessageCodec codec,
  ) {
    final chat = _ChatLog(
      id,
      log.nextId,
      codec,
      readUpTo: log.readUpTo,
      changes: HistoryChanges(log.changes),
      reactions: ChatServerReactions.fromJson(log.reactions),
      opened: log.opened,
    );
    log.messages.forEach(chat.add);
    return chat;
  }

  /// The chat's id.
  final ChatId id;

  /// The [rows]' form.
  final ChatServerMessageCodec codec;

  int nextId;
  final Map<int, Object?> rows = {};
  final Map<String, int> byClientId = {};
  final StreamController<ChatServerMessage> deliveries =
      StreamController.broadcast();
  final ValueNotifier<int?> readUpTo;

  /// The deletes and edits of messages the chat does not store.
  final HistoryChanges changes;

  /// The reactions of every message, stored or not.
  final ChatServerReactions reactions;

  /// The messages opened, stored or not, and when.
  final Map<int, DateTime?> opened;
  ChatServerScript? armed;

  /// Stores [message] at its id, the counter after it.
  void add(ChatServerMessage message) {
    rows[message.id] = codec.encode(message);
    if (message.clientMessageId case final id?) byClientId[id] = message.id;
    if (message.id >= nextId) nextId = message.id + 1;
  }

  /// Takes the stored message [id] out, its client message id with it;
  /// false when none is stored there. The counter stays.
  bool remove(int id) {
    if (rows.remove(id) == null) return false;
    byClientId.removeWhere((_, stored) => stored == id);
    return true;
  }

  /// Whether the chat has the message [id]: stored, or of the history before
  /// the first one stored and not deleted.
  bool holds(int id) =>
      rows.containsKey(id) ||
      id >= 0 &&
          id < rows.keys.fold(nextId, math.min) &&
          !changes.isDeleted(id);

  /// Every stored message, oldest first.
  List<ChatServerMessage> get messages => [
    for (final id in rows.keys.toList()..sort()) message(id),
  ];

  /// The chat as a store keeps it.
  ChatServerLog toLog() => ChatServerLog(
    nextId: nextId,
    readUpTo: readUpTo.value,
    messages: messages,
    changes: changes.all,
    reactions: reactions.toJson(),
    opened: {...opened},
  );

  void close() {
    unawaited(deliveries.close());
    readUpTo.dispose();
  }

  ChatServerMessage message(int id) => codec.decode(rows[id]);

  /// The stored messages from [from] up to, not including, [to]; none
  /// without a [from].
  List<ChatServerMessage> between(int? from, int to) => [
    if (from != null)
      for (var id = from; id < to; id++)
        if (rows.containsKey(id)) message(id),
  ];
}
