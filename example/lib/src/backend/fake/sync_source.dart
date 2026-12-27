import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_change.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_people.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source_state.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message_preview.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_rights_codec.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:l/l.dart';

/// One chat of the server's account as the log lists it before the server
/// stores a message of it: the [chat], and the end of the history it starts
/// with.
typedef _Listed = ({
  ChatServerChat chat,

  // How many messages the history holds (ids `0..shippedCount-1`): the
  // server's counter of the chat starts after them.
  int shippedCount,

  // Null for an empty history.
  IChatMessage? newest,

  // When the newest was sent, as the list dates it.
  DateTime date,
});

/// The demo server's side of account sync: one user's update log, written
/// from every change the in-process [ChatServer$Fake] makes, with its live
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
/// | the user's draft changed ([putDraft]) | `draft` |
/// | the user pinned or unpinned a chat ([setPinned]) | `pinnedOrder` |
/// | the user moved a pinned chat ([setPinnedOrder]) | `pinnedOrder` |
/// | the user muted or unmuted a chat ([setMuted]) | `chatSummary` |
/// | the user marked a chat unread or took the mark off ([setMarkedUnread]) | `chatSummary` |
/// | the user archived a chat or brought it back ([setArchived]) | `chatSummary` |
/// | the user deleted a chat or left it ([deleteChat]), or was taken out of it | `chatRemoved` |
/// | what the server says of a chat beside its messages changed | `chatSummary`, with the user's rights in it |
/// | a message's reactions changed: the user's own, a peer's ([peerReacts]), or seen by the user ([readReactions]) | `messageReactions`, the whole picture; then `chatSummary` when the count of messages with an unread one changed |
/// | messages were opened: received ones by the user, their own by whom they were sent to | `contentOpened` |
/// | the user added or removed a contact ([setContact]) | `chatSummary` |
/// | the user's chat filters changed ([saveFilter], [deleteFilter], [reorderFilters], [pinInFilter], [reorderFilterPinned]) | `filters`, the whole list |
///
/// A first run (no filters kept) starts with [seedFilters], appended to
/// the log as a `filters` update so a device with a cursor hears them too.
///
/// A chat deleted for the user (or for everyone) is gone from the list, its
/// history up to then cleared for the user, until a new message comes into
/// it; a chat the user left stays gone. Deleted for everyone, its stored
/// messages are deleted on the server too (each a `deleteMessages` the list
/// does not show).
///
/// An edit of the shipped history is not in the log: the server holds no
/// row of it, and the chat applies it from the changes the server keeps.
///
/// The server tells the user's rights in a chat with its summary. Rights that
/// are others than the log told last (a dated ban of another run, a log of a
/// build that told none) are in the log as the chat's summary again at the
/// next [load]; so is a chat whose shipped history another build made longer.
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
/// Every request goes the way of the server's others ([ChatServerRequests]):
/// it throws [SyncUnreachable] while the server cannot be reached.
final class SyncSource$Fake implements SyncSource {
  SyncSource$Fake._({
    required ChatServer$Fake server,
    required List<_Listed> chats,
    required foundation.ValueListenable<bool>? reachable,
    required KeyValueStore? store,
    required DateTime Function() now,
    required DescribeContent describe,
    required SyncSourceState kept,
    required Map<ChatId, ChatDraft> drafts,
  }) : _server = server,
       _describe = describe,
       _$filters = kept.filters ?? seedFilters,
       _$contacts = {
         ...kept.contacts ??
             [
               for (final (:chat, shippedCount: _, newest: _, date: _) in chats)
                 if (chat.contact) chat.id,
             ],
       },
       _$notifySettings = kept.notifySettings,
       _$pinned = [...kept.pinned],
       _$muted = {...kept.muted},
       _$markedUnread = {...kept.markedUnread},
       _$archived = {...kept.archived},
       _$left = {
         ...kept.left,
         for (final (:chat, shippedCount: _, newest: _, date: _) in chats)
           if (server.isRemovedFrom(chat.id)) chat.id,
       },
       _$cleared = {...kept.cleared},
       _$seeded = kept.seeded,
       _$told = {...kept.told},
       _$shipped = {...kept.shipped},
       _$drafts = {...drafts},
       _chats = {for (final listed in chats) listed.chat.id: listed},
       _reachable = reachable,
       _store = store,
       _now = now,
       _$pts = kept.pts,
       _$horizon = kept.pts,
       _$readMarks = {...kept.readMarks} {
    _$subscription = server.changes.listen(_onChange);
    _$live = foundation.ValueNotifier(_feedUpNow());
    reachable?.addListener(_followFeed);
    for (final chat in _chats.keys) {
      _$tops[chat] = _summaryOf(chat).topMessage?.id;
      _$reactions[chat] = unreadReactionsOf(chat);
    }
  }

  /// A log over [server] of its account, whose cursor, read marks, pins and
  /// mutes [store] keeps (none kept without one). It lists the account's chats
  /// ([ChatServer$Fake.chats]), none unless [listsChats]. A chat the server has
  /// not opened yet opens with its counter after its shipped history. [drafts]
  /// are the user's unsent drafts as the device kept them, by chat.
  ///
  /// The account's archived chats start in the archive and its unread ones
  /// marked unread, once per store. A store kept from before the seed gets it
  /// on its next load, each seeded chat's summary then in the log so a device
  /// that already follows it hears of them; the user's later changes to them
  /// are kept as any others.
  ///
  /// The server's messages are moved after the histories first
  /// ([ChatServer$Fake.moveAfterHistories]), the marks with them. A device
  /// that already follows the log is then answered too long, and reads the
  /// chats anew.
  static Future<SyncSource$Fake> load({
    required ChatServer$Fake server,
    required DescribeContent describe,
    bool listsChats = true,
    foundation.ValueListenable<bool>? reachable,
    KeyValueStore? store,
    Map<ChatId, ChatDraft> drafts = const {},
    DateTime Function() now = DateTime.now,
  }) async {
    final chats = [if (listsChats) ...await _listedOf(server, now())];
    final seedArchived = {
      for (final (:chat, shippedCount: _, newest: _, date: _) in chats)
        if (chat.archived) chat.id,
    };
    final seedUnread = {
      for (final (:chat, shippedCount: _, newest: _, date: _) in chats)
        if (chat.unread) chat.id,
    };
    final moves = await server.moveAfterHistories();
    final kept = (await _read(store)).moved(moves);
    // A server kept from before it told who is out of a chat learns it from the
    // log; nothing hears the change yet.
    kept.left.forEach(server.removeFromChat);
    final log = SyncSource$Fake._(
      server: server,
      chats: chats,
      reachable: reachable,
      store: store,
      now: now,
      describe: describe,
      kept: kept,
      drafts: drafts,
    );
    final seeds = kept.seeded
        ? const <ChatId>{}
        : {...seedArchived, ...seedUnread};
    if (seeds.isNotEmpty) {
      log._$archived.addAll(seedArchived);
      log._$markedUnread.addAll(seedUnread);
      log._$seeded = true;
    }
    // A first run's filters reach a device that kept its cursor too.
    if (kept.filters == null) log._append(SyncUpdate.filters(log._$filters));
    final retold = {...seeds, ...log._takeUntold()};
    if (retold.isEmpty) {
      if (moves.isNotEmpty) log._persist();
      return log;
    }
    // A log that already has updates: a device may follow it, and hears of
    // the seeded chats and of other rights only through it.
    if (kept.pts > 0) {
      for (final chat in retold) {
        if (log._chats.containsKey(chat) && !log.isGone(chat)) {
          log._append(SyncUpdate.chatSummary(log._summaryOf(chat)));
        }
      }
    }
    log._persist();
    return log;
  }

  // The account's chats with the end of the history each starts with, an hour
  // apart back from [now] in the account's own order, newest first.
  static Future<List<_Listed>> _listedOf(
    ChatServer$Fake server,
    DateTime now,
  ) async => [
    for (final (index, chat) in server.chats.indexed)
      switch (await server.messages.listed(chat.id)) {
        (:final count, :final newest) => (
          chat: chat,
          shippedCount: count,
          newest: newest,
          date: now.toUtc().subtract(Duration(hours: index + 1)),
        ),
      },
  ];

  // What an earlier run kept in [store]; the first run's when it kept nothing
  // or nothing that decodes.
  static Future<SyncSourceState> _read(KeyValueStore? store) async {
    final stored = await store?.read(namespace, _stateKey);
    if (stored == null || stored.version != SyncSourceStateCodec.version) {
      return const SyncSourceState();
    }
    try {
      return const SyncSourceStateCodec().decode(stored.value);
    } on FormatException catch (error) {
      l.w(
        'The demo update log state did not decode; starting over: '
        '${error.message}',
      );
      return const SyncSourceState();
    }
  }

  /// The chat filters a first run starts with: "Personal" (direct chats,
  /// the archive left out) and "Unread" (every kind, read chats left out).
  static final ChatFilters seedFilters = ChatFilters([
    ChatFilter(
      id: const ChatFilterId(2),
      title: 'Personal',
      kinds:
          ChatFilterKinds.contacts |
          ChatFilterKinds.nonContacts |
          ChatFilterKinds.bots,
      excludeArchived: true,
    ),
    ChatFilter(
      id: const ChatFilterId(3),
      title: 'Unread',
      kinds: ChatFilterKinds.all,
      excludeRead: true,
    ),
  ]);

  /// The store namespace a [load]ed log keeps its cursor and read marks
  /// under.
  static const String namespace = 'demo_sync';
  static const String _stateKey = 'state';

  /// How many updates one difference lists before it answers a slice.
  static const int sliceLimit = 100;

  final DescribeContent _describe;
  final ChatServer$Fake _server;
  final Map<ChatId, _Listed> _chats;
  final foundation.ValueListenable<bool>? _reachable;
  final KeyValueStore? _store;
  final DateTime Function() _now;

  /// The user the log is of: their messages are outgoing.
  SelfUser get self => _server.self;

  late final StreamSubscription<ChatServerChange> _$subscription;
  final List<({SyncUpdate update, int pts, DateTime date})> _$log = [];
  int _$pts;
  final int _$horizon;
  final Map<ChatId, int> _$readMarks;
  final Map<ChatId, int?> _$tops = {};
  final List<ChatId> _$pinned;
  final Set<ChatId> _$muted;
  final Set<ChatId> _$markedUnread;
  final Set<ChatId> _$archived;
  final Set<ChatId> _$left;

  /// The newest message of each chat the user cleared (deleted for
  /// themselves): the chat is out of the list until one newer comes.
  final Map<ChatId, int> _$cleared;
  final Map<ChatId, ChatDraft> _$drafts;

  /// The unread reactions of each chat as the last summary told them.
  final Map<ChatId, int> _$reactions = {};
  ChatFilters _$filters;
  final Set<ChatId> _$contacts;

  /// Whether the demo's seed went in ([load]): kept, so it goes in once.
  bool _$seeded;
  AccountNotifySettings _$notifySettings;

  /// The rights in each chat as the log told them last.
  final Map<ChatId, EncodedChatRights> _$told;
  final Map<ChatId, int> _$shipped;

  /// The chat whose next peer message mentions the user ([postPeer]).
  ChatId? _$mentionNext;

  /// Whether the peer message being stored was sent without sound
  /// ([postPeer]).
  bool _$silentNext = false;
  final List<_Listener> _$listeners = [];
  bool _$lost = false;
  late final foundation.ValueNotifier<bool> _$live;
  bool _$disposed = false;
  Future<void> _$written = Future.value();

  /// The chats of the account, in the order they were listed.
  Iterable<ChatServerChat> get directory =>
      _chats.values.map((listed) => listed.chat);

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

  /// Whether the live feed is up.
  foundation.ValueListenable<bool> get live => _$live;

  bool _feedUpNow() => reachable && !_$lost;

  void _followFeed() {
    if (_$disposed) return;
    final up = _feedUpNow();
    if (up == _$live.value) return;
    _$live.value = up;
    if (!up) return;
    for (final listener in List.of(_$listeners)) {
      if (!listener.stopped) listener.onResubscribed();
    }
  }

  // --- Writing the log ----------------------------------------------------------

  /// A peer posts [body] to [chatId], opening the chat on the server first
  /// when it is not open yet (its counter after the shipped history): the
  /// user [from], or the first who acts in it. With [mention] the message mentions the user (it notifies in a muted chat); with [silent] it was sent without sound.
  ChatServerMessage postPeer(
    ChatId chatId, {
    required String body,
    UserId? from,
    bool mention = false,
    bool silent = false,
  }) {
    if (!_server.isOpen(chatId)) {
      _server.open(chatId, nextId: _shippedOf(chatId));
    }
    _$mentionNext = mention ? chatId : null;
    _$silentNext = silent;
    try {
      return _server.postPeer(chatId, body: body, from: from);
    } finally {
      _$mentionNext = null;
      _$silentNext = false;
    }
  }

  // --- The account's notification settings ------------------------------------

  /// The account's notification settings per kind of chat, as the server
  /// keeps them.
  AccountNotifySettings get notifySettings => _$notifySettings;

  /// Keeps [settings] and, when they changed, logs them for every device
  /// (the `notify_settings` update).
  void setNotifySettings(AccountNotifySettings settings) {
    if (settings == _$notifySettings) return;
    _$notifySettings = settings;
    _persist();
    _append(SyncUpdate.notifySettings(settings));
  }

  int _shippedOf(ChatId chatId) => _chats[chatId]?.shippedCount ?? 0;

  // --- The user's own changes to the list -------------------------------------

  /// The user's draft of [chatId] is now [text] (none when null or blank):
  /// a draft update, which every device's row shows and dates the chat by.
  /// The same draft again changes nothing.
  void putDraft(ChatId chatId, RichText? text) {
    if (_$disposed || !_chats.containsKey(chatId)) return;
    final draft = switch (text) {
      final text? when text.plain.trim().isNotEmpty => ChatDraft(
        text: text,
        date: _now().toUtc(),
      ),
      _ => null,
    };
    if (draft?.text == _$drafts[chatId]?.text) return;
    if (draft == null) {
      _$drafts.remove(chatId);
    } else {
      _$drafts[chatId] = draft;
    }
    _append(SyncUpdate.draft(chatId, draft));
  }

  /// Whether [chatId] is pinned.
  bool isPinned(ChatId chatId) => _$pinned.contains(chatId);

  /// The pinned chats in order, every folder's.
  List<ChatId> get pinned => List.unmodifiable(_$pinned);

  /// Pins [chatId] on top of the pinned chats, or unpins it: a pinned order
  /// update.
  void setPinned(ChatId chatId, {required bool pinned}) {
    if (_$disposed || isPinned(chatId) == pinned) return;
    if (pinned) {
      _$pinned.insert(0, chatId);
    } else {
      _$pinned.remove(chatId);
    }
    _persist();
    _append(SyncUpdate.pinnedOrder([..._$pinned]));
  }

  /// Puts [folder]'s pinned chats in the order of [chats], as far as they
  /// are pinned there: the pinned chats of the folder it does not name keep
  /// their places first, the named ones follow in its order, and the other
  /// folders' pinned chats keep their ranks. A pinned order update when it
  /// changed anything.
  void setPinnedOrder(ChatFolder folder, List<ChatId> chats) {
    if (_$disposed) return;
    bool inFolder(ChatId id) =>
        (_$archived.contains(id) ? ChatFolder.archive : ChatFolder.main) ==
        folder;
    final slots = [
      for (final (index, id) in _$pinned.indexed)
        if (inFolder(id)) index,
    ];
    final ours = {for (final slot in slots) _$pinned[slot]};
    final named = [
      for (final id in chats)
        if (ours.contains(id)) id,
    ];
    final listed = {...named};
    final sequence = [
      for (final slot in slots)
        if (!listed.contains(_$pinned[slot])) _$pinned[slot],
      ...named,
    ];
    var changed = false;
    for (final (index, slot) in slots.indexed) {
      if (_$pinned[slot] == sequence[index]) continue;
      _$pinned[slot] = sequence[index];
      changed = true;
    }
    if (!changed) return;
    _persist();
    _append(SyncUpdate.pinnedOrder([..._$pinned]));
  }

  /// Whether [chatId] is muted.
  bool isMuted(ChatId chatId) => _$muted.contains(chatId);

  /// Mutes or unmutes [chatId]: the chat's summary again.
  void setMuted(ChatId chatId, {required bool muted}) {
    if (_$disposed || isMuted(chatId) == muted || !_chats.containsKey(chatId)) {
      return;
    }
    if (muted) {
      _$muted.add(chatId);
    } else {
      _$muted.remove(chatId);
    }
    _persist();
    _append(SyncUpdate.chatSummary(_summaryOf(chatId)));
  }

  /// Whether [chatId] is marked unread by hand.
  bool isMarkedUnread(ChatId chatId) => _$markedUnread.contains(chatId);

  /// Marks [chatId] unread by hand, or takes the mark off: the chat's
  /// summary again.
  void setMarkedUnread(ChatId chatId, {required bool marked}) {
    if (_$disposed ||
        isMarkedUnread(chatId) == marked ||
        !_chats.containsKey(chatId)) {
      return;
    }
    if (marked) {
      _$markedUnread.add(chatId);
    } else {
      _$markedUnread.remove(chatId);
    }
    _persist();
    _append(SyncUpdate.chatSummary(_summaryOf(chatId)));
  }

  /// Whether [chatId] is in the archive.
  bool isArchived(ChatId chatId) => _$archived.contains(chatId);

  /// Moves [chatId] to the archive or back: the chat's summary again.
  void setArchived(ChatId chatId, {required bool archived}) {
    if (_$disposed ||
        isArchived(chatId) == archived ||
        !_chats.containsKey(chatId)) {
      return;
    }
    if (archived) {
      _$archived.add(chatId);
    } else {
      _$archived.remove(chatId);
    }
    _persist();
    _append(SyncUpdate.chatSummary(_summaryOf(chatId)));
  }

  /// Whether [chatId] is out of the list: left, or cleared with nothing
  /// newer since.
  bool isGone(ChatId chatId) =>
      _$left.contains(chatId) ||
      switch (_$cleared[chatId]) {
        final upTo? => (_newestIdOf(chatId) ?? -1) <= upTo,
        null => false,
      };

  /// Deletes [chatId] from the user's list as [how] says: its history
  /// cleared for the user (for every member too with
  /// [ChatDeletion.forEveryone]), or the user leaving it. A chat removed
  /// update; a chat gone already changes nothing.
  void deleteChat(ChatId chatId, ChatDeletion how) {
    if (_$disposed || !_chats.containsKey(chatId) || isGone(chatId)) return;
    switch (how) {
      case ChatDeletion.leave:
        // The server tells the log, as when someone else takes the user out.
        return _server.removeFromChat(chatId);
      case ChatDeletion.forMe || ChatDeletion.forEveryone:
        _$cleared[chatId] = _newestIdOf(chatId) ?? -1;
    }
    _takeOut(chatId);
    if (how == ChatDeletion.forEveryone) {
      for (final message in [..._server.history(chatId)]) {
        _server.applyDelete(chatId, message.id);
      }
    }
  }

  // The chat out of the user's list, and what the user kept of it.
  void _takeOut(ChatId chatId) {
    _$pinned.remove(chatId);
    _$markedUnread.remove(chatId);
    _$drafts.remove(chatId);
    _persist();
    _append(SyncUpdate.chatRemoved(chatId));
  }

  /// How many of the user's messages in [chatId] have a reaction the user has
  /// not seen.
  int unreadReactionsOf(ChatId chatId) => _server.unreadReactionsIn(chatId);

  /// [peer]'s reactions on the message [id] of [chatId] are now
  /// [reactions], the whole set (empty takes them off); a new one on the
  /// user's own message ([toUser]) is unread. The message's reactions, and
  /// the chat's summary when its count of unread ones changed.
  void peerReacts(
    ChatId chatId,
    int id, {
    required UserId peer,
    required List<Reaction> reactions,
    bool toUser = false,
  }) {
    if (_$disposed || !_chats.containsKey(chatId) || isGone(chatId)) return;
    if (!_server.isOpen(chatId)) {
      _server.open(chatId, nextId: _shippedOf(chatId));
    }
    _server.react(chatId, id, user: peer, reactions: reactions, unread: toUser);
  }

  /// The reactions on the message [id] of [chatId] now; null for none.
  MessageReactions? reactionsOn(ChatId chatId, int id) =>
      _server.reactionsOf(chatId, id);

  /// The user saw every reaction in [chatId]; nothing when none was unread.
  void readReactions(ChatId chatId) {
    if (_$disposed) return;
    _server.seeReactions(chatId);
  }

  // The message's reactions as the server tells them now, and the chat's
  // summary when its count of unread reactions changed with them.
  void _reacted(ChatId chatId, int id, MessageReactions? reactions) {
    _append(SyncUpdate.messageReactions(chatId, id, reactions));
    final unread = unreadReactionsOf(chatId);
    if ((_$reactions[chatId] ?? 0) == unread) return;
    _$reactions[chatId] = unread;
    if (_chats.containsKey(chatId)) {
      _append(SyncUpdate.chatSummary(_summaryOf(chatId)));
    }
  }

  int? _newestIdOf(ChatId chatId) => switch (_server.history(chatId)) {
    [] => _chats[chatId]?.newest?.id,
    final history => history.last.id,
  };

  void _onChange(ChatServerChange change) {
    // A chat the account does not list (the demo's lone chat) is still in
    // the log: an open chat follows its own changes, and the list leaves it
    // out (asked by id, the server answers none).
    if (_$disposed) return;
    // A chat out of the user's list hears nothing of its messages; a new
    // one brings a cleared chat back (its summary fetched by id).
    if (_$left.contains(change.chatId)) return;
    if (switch (change) {
      ChatServerChange$Stored() => false,
      _ => isGone(change.chatId),
    }) {
      return;
    }
    if (change case ChatServerChange$Reacted(:final id, :final reactions)) {
      _reacted(change.chatId, id, reactions);
      return;
    }
    if (change case ChatServerChange$Removed(:final chatId)) {
      if (!_chats.containsKey(chatId)) return;
      _$left.add(chatId);
      return _takeOut(chatId);
    }
    final chat = change.chatId;
    final update = switch (change) {
      ChatServerChange$Stored(:final chatId, :final message) => _newMessage(
        chatId,
        message,
      ),
      ChatServerChange$Edited(:final message) => SyncUpdate.editMessage(
        chat,
        _rowOf(change.chatId, message),
        preview: _previewOf(chat, message),
      ),
      ChatServerChange$Deleted(:final chatId, :final ids) => _deleted(
        chatId,
        ids,
      ),
      ChatServerChange$PeerRead(:final upTo) => SyncUpdate.readOutbox(
        chat,
        maxId: upTo,
      ),
      ChatServerChange$UserRead(:final chatId, :final upTo) => _userRead(
        chatId,
        upTo,
      ),
      ChatServerChange$ContentOpened(:final ids, :final at) =>
        SyncUpdate.contentOpened(chat, ids, at: at),
      // Told as the chat again, with the rights in it: a device that shows the
      // rest of its facts asks for them.
      ChatServerChange$Facts() when _chats.containsKey(chat) =>
        SyncUpdate.chatSummary(_summaryOf(chat)),
      // Told above: [_reacted], [_takeOut].
      ChatServerChange$Facts() ||
      ChatServerChange$Reacted() ||
      ChatServerChange$Removed() => null,
    };
    if (update != null) _append(update);
  }

  SyncUpdate _newMessage(ChatId chatId, ChatServerMessage message) {
    final outgoing = message.senderId == self.id;
    _$tops[chatId] = message.id;
    // A message the user sent was the draft: the server clears it (the
    // chat list's patch clears it too).
    if (outgoing) _$drafts.remove(chatId);
    return SyncUpdate.newMessage(
      chatId,
      _rowOf(chatId, message),
      preview: _previewOf(chatId, message),
      outgoing: outgoing,
      clientMessageId: outgoing ? message.clientMessageId : null,
      mentionsMe: !outgoing && _$mentionNext == chatId,
      silent: _$silentNext,
      unreadCount: _unreadOf(chatId),
    );
  }

  SyncUpdate _deleted(ChatId chatId, List<int> ids) {
    if (!_chats.containsKey(chatId)) {
      return SyncUpdate.deleteMessages(chatId, ids);
    }
    final summary = _summaryOf(chatId);
    final top = summary.topMessage;
    final topChanged = top?.id != _$tops[chatId];
    _$tops[chatId] = top?.id;
    return SyncUpdate.deleteMessages(
      chatId,
      ids,
      topChanged: topChanged,
      newTop: topChanged ? top : null,
      unreadCount: summary.unreadCount,
    );
  }

  // --- Contacts and chat filters ---------------------------------------------

  /// Whether the other user of the direct chat [chatId] is a contact.
  bool isContact(ChatId chatId) => _$contacts.contains(chatId);

  /// Adds the other user of the direct chat [chatId] to the contacts, or
  /// removes them: the chat's summary again.
  void setContact(ChatId chatId, {required bool contact}) {
    if (_$disposed ||
        isContact(chatId) == contact ||
        _chats[chatId]?.chat.loggedKind != ChatKind.direct) {
      return;
    }
    if (contact) {
      _$contacts.add(chatId);
    } else {
      _$contacts.remove(chatId);
    }
    _persist();
    _append(SyncUpdate.chatSummary(_summaryOf(chatId)));
  }

  /// The user's chat filters, in order.
  ChatFilters get chatFilters => _$filters;

  /// Makes [filter] or edits the one of its id, whole (a new one last):
  /// a filters update when it changed anything.
  void saveFilter(ChatFilter filter) => _setFilters(_$filters.put(filter));

  /// Deletes the filter [id].
  void deleteFilter(ChatFilterId id) => _setFilters(_$filters.remove(id));

  /// Puts the filters in the order of [ids].
  void reorderFilters(List<ChatFilterId> ids) =>
      _setFilters(_$filters.reorder(ids));

  /// Pins [chatId] on top of the filter [id]'s own pins, or unpins it.
  void pinInFilter(ChatFilterId id, ChatId chatId, {required bool pinned}) {
    final filter = _$filters.byId(id);
    if (filter == null) return;
    _setFilters(
      _$filters.put(
        filter.copyWith(
          pinned: [
            if (pinned) chatId,
            for (final each in filter.pinned)
              if (each != chatId) each,
          ],
        ),
      ),
    );
  }

  /// Puts the filter [id]'s pinned chats in the order of [chats]: the ones
  /// it does not name first, a chat not pinned there passed over.
  void reorderFilterPinned(ChatFilterId id, List<CachedChatId> chats) {
    final filter = _$filters.byId(id);
    if (filter == null) return;
    final named = [
      for (final chat in chats)
        if (filter.pinned.contains(chat)) chat,
    ];
    _setFilters(
      _$filters.put(
        filter.copyWith(
          pinned: [
            for (final chat in filter.pinned)
              if (!named.contains(chat)) chat,
            ...named,
          ],
        ),
      ),
    );
  }

  void _setFilters(ChatFilters next) {
    if (_$disposed || next == _$filters) return;
    _$filters = next;
    _persist();
    _append(SyncUpdate.filters(next));
  }

  SyncUpdate? _userRead(ChatId chatId, int upTo) {
    if (upTo <= _readMarkOf(chatId)) return null;
    _$readMarks[chatId] = upTo;
    _persist();
    return SyncUpdate.readInbox(
      chatId,
      maxId: upTo,
      stillUnread: _unreadOf(chatId),
    );
  }

  void _append(SyncUpdate update) {
    final date = _now().toUtc();
    final pts = ++_$pts;
    if (update case SyncUpdate$ChatSummary(
      summary: ChatSummary(:final chat, :final rights?),
    )) {
      _$told[ChatId.ofAccount(chat)] = rights;
    }
    _$log.add((update: update, pts: pts, date: date));
    _persist();
    if (!_$live.value) return;
    final batch = UpdateBatch([update], pts: pts, ptsCount: 1, date: date);
    for (final listener in List.of(_$listeners)) {
      if (!listener.stopped) listener.onBatch(batch);
    }
  }

  void _persist() {
    final store = _store;
    if (store == null || _$disposed) return;
    final value = StoredValue(
      const SyncSourceStateCodec().encode(
        SyncSourceState(
          pts: _$pts,
          readMarks: _$readMarks,
          pinned: _$pinned,
          muted: _$muted,
          markedUnread: _$markedUnread,
          archived: _$archived,
          left: _$left,
          cleared: _$cleared,
          filters: _$filters,
          contacts: _$contacts,
          seeded: _$seeded,
          told: _$told,
          shipped: _$shipped,
          notifySettings: _$notifySettings,
        ),
      ),
      version: SyncSourceStateCodec.version,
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

  // The chats whose rights, or whose starting history, are not the ones the
  // log told last, which are from now on: whoever has no summary of a chat yet
  // reads it with them. A device that kept its cursor would otherwise count
  // what a newer build ships as unread, and open the chat above it.
  Set<ChatId> _takeUntold() {
    final untold = <ChatId>{};
    for (final chat in _chats.keys) {
      final rights = _rightsIn(chat);
      final shipped = _shippedOf(chat);
      if (_$told[chat] == rights && _$shipped[chat] == shipped) continue;
      _$told[chat] = rights;
      _$shipped[chat] = shipped;
      untold.add(chat);
    }
    return untold;
  }

  EncodedChatRights _rightsIn(ChatId chatId) =>
      ChatRightsCodec.textOf(_server.rightsIn(chatId));

  // --- The server's view of a chat --------------------------------------------

  // Never before the end of the history the chat starts with, which is read:
  // a mark kept by a build that shipped less may be.
  int _readMarkOf(ChatId chatId) => math.max(
    _$readMarks[chatId] ?? _shippedOf(chatId) - 1,
    _shippedOf(chatId) - 1,
  );

  int _unreadOf(ChatId chatId) {
    final mark = switch (_$cleared[chatId]) {
      final cleared? when cleared > _readMarkOf(chatId) => cleared,
      _ => _readMarkOf(chatId),
    };
    return _server
        .history(chatId)
        .where((message) => message.senderId != self.id && message.id > mark)
        .length;
  }

  ChatSummary _summaryOf(ChatId chatId) {
    final (:chat, shippedCount: _, newest: shipped, :date) = _chats[chatId]!;
    final cleared = _$cleared[chatId];
    final newest = switch (_server.history(chatId)) {
      [] => null,
      final history => history.last,
    };
    // A cleared chat shows nothing of the history before the clear.
    final shippedShown = cleared == null;
    return ChatSummary(
      chat: chatId,
      title: chat.title,
      kind: chat.loggedKind,
      peer: chat.peer,
      topMessage: switch (newest) {
        final message? => ChatTopMessage(
          id: message.id,
          sender: message.sender,
          date: message.sentAt,
          preview: _previewOf(chatId, message),
          outgoing: message.senderId == self.id,
        ),
        null => switch (shipped) {
          final newest? when shippedShown => ChatTopMessage(
            id: newest.id,
            sender: newest.sender,
            date: date,
            preview: ChatMessagePreview.of(
              newest,
              describe: _describe,
              opened: _server.marksOf(chatId, newest.id).contentOpened,
              openedAt: _server.marksOf(chatId, newest.id).contentOpenedAt,
            ),
            outgoing: newest.isFrom(self.id),
          ),
          _ => null,
        },
      },
      pinnedRank: switch (_$pinned.indexOf(chatId)) {
        < 0 => null,
        final rank => rank,
      },
      muted: _$muted.contains(chatId),
      contact:
          chat.loggedKind == ChatKind.direct && _$contacts.contains(chatId),
      bot: chat.bot,
      saved: chat.kind == ChatDeliveryKind.savedMessages,
      rights: _rightsIn(chatId),
      markedUnread: _$markedUnread.contains(chatId),
      folder: _$archived.contains(chatId)
          ? ChatFolder.archive
          : ChatFolder.main,
      draft: _$drafts[chatId],
      unreadCount: _unreadOf(chatId),
      unreadReactions: unreadReactionsOf(chatId),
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

  CachedMessage _rowOf(ChatId chatId, ChatServerMessage message) {
    final marks = _server.marksOf(chatId, message.id);
    return CachedMessage(
      id: message.id,
      sender: message.sender,
      createdAt: message.sentAt,
      updatedAt: message.editedAt ?? message.sentAt,
      body: _server.bodies.codec.encode(message),
      reactions: marks.reactions,
      contentOpened: marks.contentOpened,
      contentOpenedAt: marks.contentOpenedAt,
    );
  }

  MessagePreview _previewOf(ChatId chatId, ChatServerMessage message) {
    final marks = _server.marksOf(chatId, message.id);
    return ChatMessagePreview.ofStored(
      message.body,
      media: message.media,
      describe: _describe,
      opened: marks.contentOpened,
      openedAt: marks.contentOpenedAt,
    );
  }

  // --- SyncSource -------------------------------------------------------------

  SyncState get _current => SyncState(pts: _$pts, date: _now().toUtc());

  @override
  Future<SyncState> state() =>
      _asked(ChatServerRequest.syncState, () => _current);

  @override
  Future<Difference> difference(SyncState from, {int? limit}) => _asked(
    ChatServerRequest.difference,
    () => _differenceSince(from, limit: limit),
  );

  Difference _differenceSince(SyncState from, {required int? limit}) {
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
  Future<ChatListPage> chats({required int limit, PageToken? after}) => _asked(
    ChatServerRequest.chatList,
    () => _chatsAfter(after, limit: limit),
  );

  ChatListPage _chatsAfter(PageToken? after, {required int limit}) {
    final all = [
      for (final chat in _chats.keys)
        if (!isGone(chat)) _summaryOf(chat),
    ]..sort(ChatSummary.compare);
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
  Future<List<ChatSummary>> chatsById(Iterable<CachedChatId> ids) => _asked(
    ChatServerRequest.chatsById,
    () => [
      for (final id in ids.toSet())
        if (ChatId.ofAccount(id) case final chat
            when _chats.containsKey(chat) && !isGone(chat))
          _summaryOf(chat),
    ],
  );

  @override
  Future<ChatFilters> filters() =>
      _asked(ChatServerRequest.filters, () => _$filters);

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

  Future<T> _asked<T>(ChatServerRequest request, T Function() answer) =>
      ChatServerRequests.reach(
        () => _server.requests.answer(request, answer),
        SyncUnreachable.new,
      );

  /// Stops hearing the server and drops the listeners. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _reachable?.removeListener(_followFeed);
    _$live.dispose();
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
