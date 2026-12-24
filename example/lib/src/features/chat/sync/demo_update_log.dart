import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view/chat_scroll_view.dart' show IChatMessage;
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_message_preview.dart';
import 'package:chat_scroll_view_example/src/features/notifications/notify_settings_codec.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:l/l.dart';

/// One chat of the demo account, as the update log lists it before the
/// server stores a message of it: its title, its kind, and the history the
/// client shipped with (how many messages, and the newest).
@foundation.immutable
final class DemoSyncChat {
  /// The chat [id], called [title], of [kind]; its shipped history holds
  /// [shippedCount] messages and ends with [newest], dated [date].
  const DemoSyncChat({
    required this.id,
    required this.title,
    required this.shippedCount,
    required this.date,
    this.newest,
    this.kind = ChatKind.direct,
    this.peer,
    this.contact = false,
    this.bot = false,
  });

  /// The id of the first demo peer: past every id a backend gives the
  /// demo's own user, so the two never meet.
  static const int firstPeer = 1000000;

  /// The chat's id, as the server and the outbox name it.
  final String id;

  /// Its title.
  final String title;

  /// What kind of chat it is.
  final ChatKind kind;

  /// The other user of a direct chat; null for a group, a channel and the
  /// saved chat.
  final UserId? peer;

  /// Whether the direct chat's other user starts as a contact (the saved
  /// chat is one); [DemoUpdateLog.setContact] changes it.
  final bool contact;

  /// Whether the direct chat's other user is a bot.
  final bool bot;

  /// How many messages its shipped history holds (ids `0..shippedCount-1`):
  /// the server's counter of the chat starts after them.
  final int shippedCount;

  /// The newest shipped message, or null for an empty history.
  final IChatMessage? newest;

  /// When the newest shipped message was sent, as the list dates it.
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
/// | the user's draft changed ([putDraft]) | `draft` |
/// | the user pinned or unpinned a chat ([setPinned]) | `pinnedOrder` |
/// | the user moved a pinned chat ([setPinnedOrder]) | `pinnedOrder` |
/// | the user muted or unmuted a chat ([setMuted]) | `chatSummary` |
/// | the user marked a chat unread or took the mark off ([setMarkedUnread]) | `chatSummary` |
/// | the user archived a chat or brought it back ([setArchived]) | `chatSummary` |
/// | the user deleted a chat or left it ([deleteChat]) | `chatRemoved` |
/// | a message's reactions changed: the user's own, a peer's ([peerReacts]), or seen by the user ([readReactions]) | `messageReactions`, the whole picture; then `chatSummary` when the count of messages with an unread one changed |
/// | the user added or removed a contact ([setContact]) | `chatSummary` |
/// | the user's chat filters changed ([saveFilter], [deleteFilter], [reorderFilters], [pinInFilter], [reorderFilterPinned]) | `filters`, the whole list |
///
/// A first run (no filters kept) starts with [demoFilters], appended to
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
    required foundation.ValueListenable<bool>? reachable,
    required KeyValueStore? store,
    required this.latency,
    required DateTime Function() now,
    required int pts,
    required Map<String, int> readMarks,
    required List<String> pinned,
    required Set<String> muted,
    required Set<String> markedUnread,
    required Set<String> archived,
    required Set<String> left,
    required Map<String, int> cleared,
    required Map<String, ChatDraft> drafts,
    required ChatFilters filters,
    required Set<String> contacts,
    required AccountNotifySettings notifySettings,
  }) : _server = server,
       _$filters = filters,
       _$contacts = contacts,
       _$notifySettings = notifySettings,
       _$pinned = pinned,
       _$muted = muted,
       _$markedUnread = markedUnread,
       _$archived = archived,
       _$left = left,
       _$cleared = cleared,
       _$drafts = drafts,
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
    server.anonymousReactions.addAll([
      for (final chat in chats)
        if (chat.kind == ChatKind.channel) chat.id,
    ]);
    for (final chat in _chats.keys) {
      _$tops[chat] = _summaryOf(chat).topMessage?.id;
      _$reactions[chat] = unreadReactionsOf(chat);
    }
  }

  /// A log over [server] for [user], listing [chats], whose cursor, read
  /// marks, pins and mutes [store] keeps (none kept without one). A chat
  /// the server has not opened yet opens with its counter after its shipped
  /// history. [drafts] are the user's unsent drafts as the device kept them,
  /// by chat.
  ///
  /// The demo's seed goes in once per store: the chats of [seedArchived]
  /// start in the archive and those of [seedUnread] marked unread. A store
  /// kept from before the seed gets it on its next load, each seeded chat's
  /// summary then in the log so a device that already follows it hears of
  /// them; the user's later changes to them are kept as any others.
  static Future<DemoUpdateLog> load({
    required DemoChatServer server,
    required List<DemoSyncChat> chats,
    required String user,
    foundation.ValueListenable<bool>? reachable,
    KeyValueStore? store,
    Map<String, ChatDraft> drafts = const {},
    Set<String> seedArchived = const {},
    Set<String> seedUnread = const {},
    Duration latency = defaultLatency,
    DateTime Function() now = DateTime.now,
  }) async {
    var pts = 0;
    var readMarks = <String, int>{};
    var pinned = <String>[];
    var muted = <String>{};
    var markedUnread = <String>{};
    var archived = <String>{};
    var left = <String>{};
    var cleared = <String, int>{};
    ChatFilters? filters;
    Set<String>? contacts;
    var seeded = false;
    var notifySettings = AccountNotifySettings.standard;
    if (store != null) {
      if (await store.read(namespace, _stateKey) case StoredValue(
        version: _stateVersion,
        :final value,
      )) {
        final state = jsonDecode(value);
        switch (state) {
          case {
            'pts': final int stored,
            'read': final Map<String, Object?> read,
          }:
            pts = stored;
            readMarks = {
              for (final MapEntry(:key, :value) in read.entries)
                if (value case final int mark) key: mark,
            };
            // Kept since the chat list's pins and mutes: absent before.
            if (state case {'pinned': final List<Object?> kept}) {
              pinned = [...kept.whereType<String>()];
            }
            if (state case {'muted': final List<Object?> kept}) {
              muted = {...kept.whereType<String>()};
            }
            // Kept since the chat list's commands: absent before.
            if (state case {'markedUnread': final List<Object?> kept}) {
              markedUnread = {...kept.whereType<String>()};
            }
            if (state case {'archived': final List<Object?> kept}) {
              archived = {...kept.whereType<String>()};
            }
            if (state case {'left': final List<Object?> kept}) {
              left = {...kept.whereType<String>()};
            }
            // Kept since the demo's seed: absent before.
            if (state case {'seeded': true}) seeded = true;
            if (state case {'cleared': final Map<String, Object?> kept}) {
              cleared = {
                for (final MapEntry(:key, :value) in kept.entries)
                  if (value case final int id) key: id,
              };
            }
            // Kept since the chat filters: absent before.
            if (state case {'filters': final List<Object?> kept}) {
              filters = _DemoFilterJson.decodeAll(kept);
            }
            if (state case {'contacts': final List<Object?> kept}) {
              contacts = {...kept.whereType<String>()};
            }
            // Kept since the notification settings: absent before.
            if (state case {'notify': final Map<String, Object?> kept}) {
              try {
                notifySettings = const NotifySettingsCodec().decode(kept);
              } on FormatException catch (error) {
                l.w('The demo notification settings did not decode: $error');
              }
            }
          case _:
            l.w('The demo update log state did not decode; starting over');
        }
      }
    }
    final seeds = seeded ? const <String>{} : {...seedArchived, ...seedUnread};
    archived.addAll(seeds.intersection(seedArchived));
    markedUnread.addAll(seeds.intersection(seedUnread));
    final log = DemoUpdateLog._(
      server: server,
      chats: chats,
      user: user,
      reachable: reachable,
      store: store,
      latency: latency,
      now: now,
      pts: pts,
      readMarks: readMarks,
      pinned: pinned,
      muted: muted,
      markedUnread: markedUnread,
      archived: archived,
      left: left,
      cleared: cleared,
      drafts: {...drafts},
      filters: filters ?? demoFilters,
      contacts:
          contacts ??
          {
            for (final chat in chats)
              if (chat.contact) chat.id,
          },
      notifySettings: notifySettings,
    ).._$seeded = seeded || seeds.isNotEmpty;
    // A first run's filters reach a device that kept its cursor too.
    if (filters == null) log._append(SyncUpdate.filters(log._$filters));
    if (seeds.isEmpty) return log;
    // A log that already has updates: a device may follow it, and hears of
    // the seeded chats only through it.
    if (pts > 0) {
      for (final chat in seeds) {
        if (log._chats.containsKey(chat)) {
          log._append(SyncUpdate.chatSummary(log._summaryOf(chat)));
        }
      }
    }
    log._persist();
    return log;
  }

  /// The chat filters a first run starts with: "Personal" (direct chats,
  /// the archive left out) and "Unread" (every kind, read chats left out).
  static final ChatFilters demoFilters = ChatFilters([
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

  /// How long each request takes.
  final Duration latency;

  late final StreamSubscription<DemoServerChange> _$subscription;
  final List<({SyncUpdate update, int pts, DateTime date})> _$log = [];
  int _$pts;
  final int _$horizon;
  final Map<String, int> _$readMarks;
  final Map<String, int?> _$tops = {};
  final List<String> _$pinned;
  final Set<String> _$muted;
  final Set<String> _$markedUnread;
  final Set<String> _$archived;
  final Set<String> _$left;

  /// The newest message of each chat the user cleared (deleted for
  /// themselves): the chat is out of the list until one newer comes.
  final Map<String, int> _$cleared;
  final Map<String, ChatDraft> _$drafts;

  /// The unread reactions of each chat as the last summary told them.
  final Map<String, int> _$reactions = {};
  ChatFilters _$filters;
  final Set<String> _$contacts;

  /// Whether the demo's seed went in ([load]): kept, so it goes in once.
  bool _$seeded = false;
  AccountNotifySettings _$notifySettings;

  /// The chat whose next peer message mentions the user ([postPeer]).
  String? _$mentionNext;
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
  /// when it is not open yet (its counter after the shipped history); with
  /// [mention] the message mentions the user (it notifies in a muted chat).
  DemoServerMessage postPeer(
    String chatId, {
    required String body,
    bool mention = false,
  }) {
    if (!_server.isOpen(chatId)) {
      _server.open(chatId, nextId: _shippedOf(chatId));
    }
    _$mentionNext = mention ? chatId : null;
    try {
      return _server.postPeer(chatId, body: body);
    } finally {
      _$mentionNext = null;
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

  int _shippedOf(String chatId) => _chats[chatId]?.shippedCount ?? 0;

  // --- The user's own changes to the list -------------------------------------

  /// The user's draft of [chatId] is now [text] (none when null or blank):
  /// a draft update, which every device's row shows and dates the chat by.
  /// The same draft again changes nothing.
  void putDraft(String chatId, RichText? text) {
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
    _append(SyncUpdate.draft(CachedChatId(chatId), draft));
  }

  /// Whether [chatId] is pinned.
  bool isPinned(String chatId) => _$pinned.contains(chatId);

  /// The pinned chats in order, every folder's.
  List<String> get pinned => List.unmodifiable(_$pinned);

  /// Pins [chatId] on top of the pinned chats, or unpins it: a pinned order
  /// update.
  void setPinned(String chatId, {required bool pinned}) {
    if (_$disposed || isPinned(chatId) == pinned) return;
    if (pinned) {
      _$pinned.insert(0, chatId);
    } else {
      _$pinned.remove(chatId);
    }
    _persist();
    _append(
      SyncUpdate.pinnedOrder([for (final id in _$pinned) CachedChatId(id)]),
    );
  }

  /// Puts [folder]'s pinned chats in the order of [chats], as far as they
  /// are pinned there: the pinned chats of the folder it does not name keep
  /// their places first, the named ones follow in its order, and the other
  /// folders' pinned chats keep their ranks. A pinned order update when it
  /// changed anything.
  void setPinnedOrder(ChatFolder folder, List<String> chats) {
    if (_$disposed) return;
    bool inFolder(String id) =>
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
    _append(
      SyncUpdate.pinnedOrder([for (final id in _$pinned) CachedChatId(id)]),
    );
  }

  /// Whether [chatId] is muted.
  bool isMuted(String chatId) => _$muted.contains(chatId);

  /// Mutes or unmutes [chatId]: the chat's summary again.
  void setMuted(String chatId, {required bool muted}) {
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
  bool isMarkedUnread(String chatId) => _$markedUnread.contains(chatId);

  /// Marks [chatId] unread by hand, or takes the mark off: the chat's
  /// summary again.
  void setMarkedUnread(String chatId, {required bool marked}) {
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
  bool isArchived(String chatId) => _$archived.contains(chatId);

  /// Moves [chatId] to the archive or back: the chat's summary again.
  void setArchived(String chatId, {required bool archived}) {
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
  bool isGone(String chatId) =>
      _$left.contains(chatId) ||
      switch (_$cleared[chatId]) {
        final upTo? => (_newestIdOf(chatId) ?? -1) <= upTo,
        null => false,
      };

  /// Deletes [chatId] from the user's list as [how] says: its history
  /// cleared for the user (for every member too with
  /// [ChatDeletion.forEveryone]), or the user leaving it. A chat removed
  /// update; a chat gone already changes nothing.
  void deleteChat(String chatId, ChatDeletion how) {
    if (_$disposed || !_chats.containsKey(chatId) || isGone(chatId)) return;
    switch (how) {
      case ChatDeletion.leave:
        _$left.add(chatId);
      case ChatDeletion.forMe || ChatDeletion.forEveryone:
        _$cleared[chatId] = _newestIdOf(chatId) ?? -1;
    }
    _$pinned.remove(chatId);
    _$markedUnread.remove(chatId);
    _$drafts.remove(chatId);
    _persist();
    _append(SyncUpdate.chatRemoved(CachedChatId(chatId)));
    if (how == ChatDeletion.forEveryone) {
      for (final message in [..._server.history(chatId)]) {
        _server.applyDelete(chatId, message.id);
      }
    }
  }

  /// How many of the user's messages in [chatId] have a reaction the user has
  /// not seen.
  int unreadReactionsOf(String chatId) => _server.unreadReactionsIn(chatId);

  /// [peer]'s reactions on the message [id] of [chatId] are now
  /// [reactions], the whole set (empty takes them off); a new one on the
  /// user's own message ([toUser]) is unread. The message's reactions, and
  /// the chat's summary when its count of unread ones changed.
  void peerReacts(
    String chatId,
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
  MessageReactions? reactionsOn(String chatId, int id) =>
      _server.reactionsOf(chatId, id);

  /// The user saw [chatId]'s reactions (they opened it): none unread;
  /// nothing when none were.
  void readReactions(String chatId) {
    if (_$disposed) return;
    _server.seeReactions(chatId);
  }

  // The message's reactions as the server tells them now, and the chat's
  // summary when its count of unread reactions changed with them.
  void _reacted(String chatId, int id, MessageReactions? reactions) {
    _append(SyncUpdate.messageReactions(CachedChatId(chatId), id, reactions));
    final unread = unreadReactionsOf(chatId);
    if ((_$reactions[chatId] ?? 0) == unread) return;
    _$reactions[chatId] = unread;
    if (_chats.containsKey(chatId)) {
      _append(SyncUpdate.chatSummary(_summaryOf(chatId)));
    }
  }

  int? _newestIdOf(String chatId) => switch (_server.history(chatId)) {
    [] => _chats[chatId]?.newest?.id,
    final history => history.last.id,
  };

  void _onChange(DemoServerChange change) {
    // A chat the account does not list (the demo's lone chat) is still in
    // the log: an open chat follows its own changes, and the list leaves it
    // out (asked by id, the server answers none).
    if (_$disposed) return;
    // A chat out of the user's list hears nothing of its messages; a new
    // one brings a cleared chat back (its summary fetched by id).
    if (_$left.contains(change.chatId)) return;
    if (switch (change) {
      DemoServerChange$Stored() => false,
      _ => isGone(change.chatId),
    }) {
      return;
    }
    if (change case DemoServerChange$Reacted(:final id, :final reactions)) {
      _reacted(change.chatId, id, reactions);
      return;
    }
    final chat = CachedChatId(change.chatId);
    final update = switch (change) {
      DemoServerChange$Stored(:final chatId, :final message) => _newMessage(
        chatId,
        message,
      ),
      DemoServerChange$Edited(:final message) => SyncUpdate.editMessage(
        chat,
        _rowOf(change.chatId, message),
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
      // Told by [_reacted] above.
      DemoServerChange$Reacted() => null,
    };
    if (update != null) _append(update);
  }

  SyncUpdate _newMessage(String chatId, DemoServerMessage message) {
    final outgoing = message.sender == user;
    _$tops[chatId] = message.id;
    // A message the user sent was the draft: the server clears it (the
    // chat list's patch clears it too).
    if (outgoing) _$drafts.remove(chatId);
    return SyncUpdate.newMessage(
      CachedChatId(chatId),
      _rowOf(chatId, message),
      preview: _previewOf(message),
      outgoing: outgoing,
      clientMessageId: outgoing ? message.clientMessageId : null,
      mentionsMe: !outgoing && _$mentionNext == chatId,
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

  // --- Contacts and chat filters ---------------------------------------------

  /// Whether the other user of the direct chat [chatId] is a contact.
  bool isContact(String chatId) => _$contacts.contains(chatId);

  /// Adds the other user of the direct chat [chatId] to the contacts, or
  /// removes them: the chat's summary again.
  void setContact(String chatId, {required bool contact}) {
    if (_$disposed ||
        isContact(chatId) == contact ||
        _chats[chatId]?.kind != ChatKind.direct) {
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
  void pinInFilter(ChatFilterId id, String chatId, {required bool pinned}) {
    final filter = _$filters.byId(id);
    if (filter == null) return;
    final chat = CachedChatId(chatId);
    _setFilters(
      _$filters.put(
        filter.copyWith(
          pinned: [
            if (pinned) chat,
            for (final each in filter.pinned)
              if (each != chat) each,
          ],
        ),
      ),
    );
  }

  /// Puts the filter [id]'s pinned chats in the order of [chats]: the ones
  /// it does not name first, a chat not pinned there passed over.
  void reorderFilterPinned(ChatFilterId id, List<String> chats) {
    final filter = _$filters.byId(id);
    if (filter == null) return;
    final named = [
      for (final chat in chats)
        if (filter.pinned.contains(CachedChatId(chat))) CachedChatId(chat),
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
      jsonEncode({
        'pts': _$pts,
        'read': _$readMarks,
        'pinned': _$pinned,
        'muted': [..._$muted],
        'markedUnread': [..._$markedUnread],
        'archived': [..._$archived],
        'left': [..._$left],
        'cleared': _$cleared,
        'filters': _DemoFilterJson.encodeAll(_$filters),
        'contacts': [..._$contacts],
        if (_$seeded) 'seeded': true,
        'notify': const NotifySettingsCodec().encode(_$notifySettings),
      }),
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

  int _readMarkOf(String chatId) =>
      _$readMarks[chatId] ?? _shippedOf(chatId) - 1;

  int _unreadOf(String chatId) {
    final mark = switch (_$cleared[chatId]) {
      final cleared? when cleared > _readMarkOf(chatId) => cleared,
      _ => _readMarkOf(chatId),
    };
    return _server
        .history(chatId)
        .where((message) => message.sender != user && message.id > mark)
        .length;
  }

  ChatSummary _summaryOf(String chatId) {
    final chat = _chats[chatId]!;
    final cleared = _$cleared[chatId];
    final newest = switch (_server.history(chatId)) {
      [] => null,
      final history => history.last,
    };
    // A cleared chat shows nothing of the history before the clear.
    final shippedShown = cleared == null;
    return ChatSummary(
      chat: CachedChatId(chatId),
      title: chat.title,
      kind: chat.kind,
      peer: chat.peer,
      topMessage: switch (newest) {
        final message? => ChatTopMessage(
          id: message.id,
          sender: message.sender,
          date: message.sentAt,
          preview: _previewOf(message),
          outgoing: message.sender == user,
        ),
        null => switch (chat.newest) {
          final newest? when shippedShown => ChatTopMessage(
            id: newest.id,
            sender: newest.sender,
            date: chat.date,
            preview: ChatMessagePreview.of(newest),
            outgoing: newest.sender == user,
          ),
          _ => null,
        },
      },
      pinnedRank: switch (_$pinned.indexOf(chatId)) {
        < 0 => null,
        final rank => rank,
      },
      muted: _$muted.contains(chatId),
      contact: chat.kind == ChatKind.direct && _$contacts.contains(chatId),
      bot: chat.bot,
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

  CachedMessage _rowOf(String chatId, DemoServerMessage message) =>
      CachedMessage(
        id: message.id,
        sender: message.sender,
        createdAt: message.sentAt,
        updatedAt: message.editedAt ?? message.sentAt,
        body: jsonEncode(const DemoServerMessageCodec().encode(message)),
        reactions: _server.reactionsOf(chatId, message.id),
      );

  static MessagePreview _previewOf(DemoServerMessage message) =>
      ChatMessagePreview.ofStored(message.body, media: message.media);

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
  Future<List<ChatSummary>> chatsById(Iterable<CachedChatId> ids) async {
    await _request();
    return [
      for (final id in ids.toSet())
        if (_chats.containsKey(id.value) && !isGone(id.value))
          _summaryOf(id.value),
    ];
  }

  @override
  Future<ChatFilters> filters() async {
    await _request();
    return _$filters;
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

// The demo log's own keeping of the chat filters: one JSON object each.
abstract final class _DemoFilterJson {
  static List<Object?> encodeAll(ChatFilters filters) => [
    for (final filter in filters.all)
      {
        'id': filter.id.value,
        'title': filter.title,
        'kinds': filter.kinds.value,
        'excludeMuted': filter.excludeMuted,
        'excludeRead': filter.excludeRead,
        'excludeArchived': filter.excludeArchived,
        'always': [for (final chat in filter.always) chat.value],
        'never': [for (final chat in filter.never) chat.value],
        'pinned': [for (final chat in filter.pinned) chat.value],
      },
  ];

  // A filter that does not decode is dropped.
  static ChatFilters decodeAll(List<Object?> json) => ChatFilters([
    for (final item in json)
      if (item case {
        'id': final int id,
        'title': final String title,
        'kinds': final int kinds,
        'excludeMuted': final bool excludeMuted,
        'excludeRead': final bool excludeRead,
        'excludeArchived': final bool excludeArchived,
        'always': final List<Object?> always,
        'never': final List<Object?> never,
        'pinned': final List<Object?> pinned,
      } when kinds & ~ChatFilterKinds.all.value == 0)
        ChatFilter(
          id: ChatFilterId(id),
          title: title,
          kinds: ChatFilterKinds(kinds),
          excludeMuted: excludeMuted,
          excludeRead: excludeRead,
          excludeArchived: excludeArchived,
          always: [for (final c in always.whereType<String>()) CachedChatId(c)],
          never: [for (final c in never.whereType<String>()) CachedChatId(c)],
          pinned: [for (final c in pinned.whereType<String>()) CachedChatId(c)],
        ),
  ]);
}

final class _Listener {
  _Listener(this.onBatch, this.onResubscribed);

  final void Function(UpdateBatch batch) onBatch;
  final void Function() onResubscribed;
  bool stopped = false;
}
