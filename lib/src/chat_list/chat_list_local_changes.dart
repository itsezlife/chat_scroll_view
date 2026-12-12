import 'package:content_model/content_model.dart'
    show CachedChatId, ChatFilters, ChatFolder, ChatSummary, ChatTopMessage;
import 'package:flutter/foundation.dart'
    show ChangeNotifier, listEquals, setEquals;
import 'package:meta/meta.dart';

/// Which part of a chat's summary a [ChatListLocalChange] sets: one change
/// of each per chat, the newest winning.
enum ChatListLocalSlot {
  /// Read or marked unread.
  read,

  /// Pinned or not.
  pin,

  /// Muted or not.
  mute,

  /// The folder.
  folder,

  /// Gone from the list.
  presence,
}

/// One change the user made to a chat of the list that the server has not
/// confirmed yet, shown over the server's summary.
@immutable
sealed class ChatListLocalChange {
  const ChatListLocalChange._();

  /// Read: nothing unread, no mention, not marked unread.
  const factory ChatListLocalChange.read() = ChatListLocalChange$Read;

  /// Read up to [upTo], the message id the chat's read mark names, from
  /// inside the chat: [read] are the incoming messages read on the way
  /// (their ids), so the count drops by those the server still counts.
  const factory ChatListLocalChange.readUpTo(int upTo, {Set<int> read}) =
      ChatListLocalChange$ReadUpTo;

  /// Marked unread by hand.
  const factory ChatListLocalChange.markedUnread() =
      ChatListLocalChange$MarkedUnread;

  /// Pinned on top of the pinned chats, or unpinned.
  const factory ChatListLocalChange.pinned({required bool pinned}) =
      ChatListLocalChange$Pinned;

  /// Muted, or not.
  const factory ChatListLocalChange.muted({required bool muted}) =
      ChatListLocalChange$Muted;

  /// In [folder].
  const factory ChatListLocalChange.folder(ChatFolder folder) =
      ChatListLocalChange$Folder;

  /// Gone from the list (deleted, left).
  const factory ChatListLocalChange.removed() = ChatListLocalChange$Removed;

  /// The part of the summary it sets.
  ChatListLocalSlot get slot;

  /// Whether [summary] (the server's; null for none) shows it already.
  bool agrees(ChatSummary? summary);

  /// The change [ChatListLocalChanges.put] keeps when this one comes over
  /// [previous], the change of the same chat and slot before it; null
  /// keeps this one alone (it replaces [previous]).
  ChatListLocalChange? over(ChatListLocalChange previous) => null;
}

/// See [ChatListLocalChange.read].
final class ChatListLocalChange$Read extends ChatListLocalChange {
  /// See [ChatListLocalChange.read].
  const ChatListLocalChange$Read() : super._();

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.read;

  @override
  bool agrees(ChatSummary? summary) =>
      summary != null && summary.unreadCount == 0 && !summary.markedUnread;

  @override
  bool operator ==(Object other) => other is ChatListLocalChange$Read;

  @override
  int get hashCode => (ChatListLocalChange$Read).hashCode;

  @override
  String toString() => 'ChatListLocalChange.read';
}

/// See [ChatListLocalChange.readUpTo].
///
/// | The server's summary | Shown |
/// | --- | --- |
/// | its read mark at or past [upTo] | the server's (the change agrees) |
/// | its top message at or below [upTo] | nothing unread, no mention |
/// | else | its count less the [read] ids past its read mark, never below 0; no more mentions than that |
///
/// Either way the mark is raised to [upTo] and a manual unread mark is
/// cleared. It goes once the server's mark reaches [upTo], settled or not
/// (a read mark only rises). Put over another read up to, the two add up (the higher mark,
/// both sets of ids); put over a whole read, the whole read stays.
final class ChatListLocalChange$ReadUpTo extends ChatListLocalChange {
  /// See [ChatListLocalChange.readUpTo].
  const ChatListLocalChange$ReadUpTo(this.upTo, {this.read = const {}})
    : super._();

  /// The id the read mark names.
  final int upTo;

  /// The incoming messages read (their ids).
  final Set<int> read;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.read;

  @override
  bool agrees(ChatSummary? summary) =>
      summary != null && summary.readInboxMaxId >= upTo;

  @override
  ChatListLocalChange? over(ChatListLocalChange previous) => switch (previous) {
    ChatListLocalChange$Read() => previous,
    ChatListLocalChange$ReadUpTo(upTo: final before, read: final earlier) =>
      ChatListLocalChange$ReadUpTo(
        upTo > before ? upTo : before,
        read: {...earlier, ...read},
      ),
    _ => null,
  };

  /// [summary] as this read shows it: its counts and marks the server's,
  /// [top] the server's top message (by default [summary]'s; a message on
  /// its way shown over it is not the server's).
  ChatSummary applyTo(ChatSummary summary, {ChatTopMessage? top}) {
    if (agrees(summary)) return summary;
    final unread = switch (top ?? summary.topMessage) {
      final top? when top.id <= upTo => 0,
      _ => () {
        final mark = summary.readInboxMaxId;
        final seen = read.where((id) => id > mark).length;
        return summary.unreadCount > seen ? summary.unreadCount - seen : 0;
      }(),
    };
    return summary.copyWith(
      unreadCount: unread,
      unreadMentions: summary.unreadMentions < unread
          ? summary.unreadMentions
          : unread,
      unreadReactions: unread == 0 ? 0 : null,
      markedUnread: false,
      readInboxMaxId: upTo,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChatListLocalChange$ReadUpTo &&
      other.upTo == upTo &&
      setEquals(other.read, read);

  @override
  int get hashCode => Object.hash(
    ChatListLocalChange$ReadUpTo,
    upTo,
    Object.hashAllUnordered(read),
  );

  @override
  String toString() =>
      'ChatListLocalChange.readUpTo($upTo, ${read.length} read)';
}

/// See [ChatListLocalChange.markedUnread].
final class ChatListLocalChange$MarkedUnread extends ChatListLocalChange {
  /// See [ChatListLocalChange.markedUnread].
  const ChatListLocalChange$MarkedUnread() : super._();

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.read;

  @override
  bool agrees(ChatSummary? summary) => summary?.markedUnread ?? false;

  @override
  bool operator ==(Object other) => other is ChatListLocalChange$MarkedUnread;

  @override
  int get hashCode => (ChatListLocalChange$MarkedUnread).hashCode;

  @override
  String toString() => 'ChatListLocalChange.markedUnread';
}

/// See [ChatListLocalChange.pinned].
final class ChatListLocalChange$Pinned extends ChatListLocalChange {
  /// See [ChatListLocalChange.pinned].
  const ChatListLocalChange$Pinned({required this.pinned}) : super._();

  /// Whether the chat is pinned.
  final bool pinned;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.pin;

  @override
  bool agrees(ChatSummary? summary) =>
      summary != null && (summary.pinnedRank != null) == pinned;

  @override
  bool operator ==(Object other) =>
      other is ChatListLocalChange$Pinned && other.pinned == pinned;

  @override
  int get hashCode => Object.hash(ChatListLocalChange$Pinned, pinned);

  @override
  String toString() => 'ChatListLocalChange.pinned($pinned)';
}

/// See [ChatListLocalChange.muted].
final class ChatListLocalChange$Muted extends ChatListLocalChange {
  /// See [ChatListLocalChange.muted].
  const ChatListLocalChange$Muted({required this.muted}) : super._();

  /// Whether the chat is muted.
  final bool muted;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.mute;

  @override
  bool agrees(ChatSummary? summary) => summary?.muted == muted;

  @override
  bool operator ==(Object other) =>
      other is ChatListLocalChange$Muted && other.muted == muted;

  @override
  int get hashCode => Object.hash(ChatListLocalChange$Muted, muted);

  @override
  String toString() => 'ChatListLocalChange.muted($muted)';
}

/// See [ChatListLocalChange.folder].
final class ChatListLocalChange$Folder extends ChatListLocalChange {
  /// See [ChatListLocalChange.folder].
  const ChatListLocalChange$Folder(this.folder) : super._();

  /// The folder.
  final ChatFolder folder;

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.folder;

  @override
  bool agrees(ChatSummary? summary) => summary?.folder == folder;

  @override
  bool operator ==(Object other) =>
      other is ChatListLocalChange$Folder && other.folder == folder;

  @override
  int get hashCode => Object.hash(ChatListLocalChange$Folder, folder);

  @override
  String toString() => 'ChatListLocalChange.folder($folder)';
}

/// See [ChatListLocalChange.removed].
final class ChatListLocalChange$Removed extends ChatListLocalChange {
  /// See [ChatListLocalChange.removed].
  const ChatListLocalChange$Removed() : super._();

  @override
  ChatListLocalSlot get slot => ChatListLocalSlot.presence;

  @override
  bool agrees(ChatSummary? summary) => summary == null;

  @override
  bool operator ==(Object other) => other is ChatListLocalChange$Removed;

  @override
  int get hashCode => (ChatListLocalChange$Removed).hashCode;

  @override
  String toString() => 'ChatListLocalChange.removed';
}

/// The user's changes to the chat list that the server has not confirmed,
/// shown over the server's summaries at once (the optimistic patch). The
/// chat list's counterpart of a chat's pending deletes hiding their rows.
///
/// The host [put]s a change when the user makes it and [settle]s it when
/// the server answers; a `SyncChatListDataSource` given these changes
/// shows [apply] of the server's list.
///
/// | Trigger | Change |
/// | --- | --- |
/// | [put] | shown over the server's summary from now on; a change of the same chat and [ChatListLocalSlot] before it is replaced (a read up to adds to an earlier read up to, see [ChatListLocalChange.over]) |
/// | [settle], applied, the server's summary agrees already | gone: the server's summary shows it |
/// | [settle], applied, not yet | kept until the server's summary of the chat next changes (the log bringing the change, or a newer one from elsewhere) |
/// | [settle], not applied (refused, dropped) | gone: the server's summary shows again |
/// | [withdraw] | gone at once (an undo before anything was sent) |
///
/// A pinned chat goes on top of the server's pinned ones, the newest pin
/// first.
///
/// Three more changes belong to no chat's slot:
///
/// | Change | Shown | Gone |
/// | --- | --- | --- |
/// | a folder's pinned order ([putPinnedOrder]) | the folder's pinned chats in that order, a chat pinned since and not in it above them; the ranks they held dealt out again, so other folders keep theirs | [settlePinnedOrder]: refused, at once; applied, when the server's order agrees, else when it next changes; a newer order replaces it |
/// | the user's chat filters ([putFilters]: a filter saved, deleted, reordered, pinned in) | [applyFilters]: these filters in place of the server's | [settleFilters], once every write put is answered: refused, at once; applied, when the server's filters equal them, else when the server's next change; a newer put replaces them |
/// | a message on its way ([putOutgoing]) | as the chat's top message while it is not older than the server's, so the chat is dated by it | [settleOutgoing] (sent): when the server's top message is the user's and as new, or the server's summary next changes, so the server's copy takes its place with no flicker back; [withdrawOutgoing] (cancelled): at once |
///
/// Notifies its listeners on every change of what [apply] answers.
final class ChatListLocalChanges extends ChangeNotifier {
  final Map<(CachedChatId, ChatListLocalSlot), _Entry> _$entries = {};
  final Map<ChatFolder, _OrderEntry> _$orders = {};
  final Map<CachedChatId, _OutgoingEntry> _$outgoing = {};
  _FiltersEntry? _$filters;
  ChatFilters _$serverFilters = ChatFilters.empty;
  Map<CachedChatId, ChatSummary> _$server = const {};
  int _$sequence = 0;

  /// Whether no change is pending.
  bool get isEmpty =>
      _$entries.isEmpty &&
      _$orders.isEmpty &&
      _$outgoing.isEmpty &&
      _$filters == null;

  /// The chat filters shown in place of the server's, or null.
  ChatFilters? get pendingFilters => _$filters?.filters;

  /// The pending pinned order of [folder], or null.
  List<CachedChatId>? pinnedOrderOf(ChatFolder folder) =>
      _$orders[folder]?.order;

  /// The message on its way shown as [chat]'s top message, or null.
  ChatTopMessage? outgoingOf(CachedChatId chat) => _$outgoing[chat]?.top;

  /// The pending change of [chat] in [slot], or null.
  ChatListLocalChange? changeOf(CachedChatId chat, ChatListLocalSlot slot) =>
      _$entries[(chat, slot)]?.change;

  /// Shows [change] of [chat] from now on, in place of the change of the
  /// same slot before it, or added to it ([ChatListLocalChange.over]: a
  /// read up to a newer message over a read up to an older one).
  void put(CachedChatId chat, ChatListLocalChange change) {
    final key = (chat, change.slot);
    final shown = switch (_$entries[key]) {
      final entry? => change.over(entry.change) ?? change,
      null => change,
    };
    if (_$entries[key] case _Entry(
      change: final before,
      settledOver: null,
    ) when before == shown) {
      return;
    }
    _$entries[key] = _Entry(shown, _$sequence++);
    notifyListeners();
  }

  /// The server answered [chat]'s change in [slot]: [applied], or refused
  /// (or dropped). See the class table.
  void settle(
    CachedChatId chat,
    ChatListLocalSlot slot, {
    required bool applied,
  }) {
    final key = (chat, slot);
    final entry = _$entries[key];
    if (entry == null) return;
    if (!applied || entry.change.agrees(_$server[chat])) {
      _$entries.remove(key);
      notifyListeners();
      return;
    }
    entry.settledOver = _$server[chat] ?? _absent;
  }

  /// Takes [chat]'s change in [slot] back at once.
  void withdraw(CachedChatId chat, ChatListLocalSlot slot) {
    if (_$entries.remove((chat, slot)) != null) notifyListeners();
  }

  // --- Pinned order ----------------------------------------------------------

  /// Shows [folder]'s pinned chats in [order] from now on, in place of an
  /// order put before.
  void putPinnedOrder(ChatFolder folder, List<CachedChatId> order) {
    _$orders[folder] = _OrderEntry(List<CachedChatId>.unmodifiable(order));
    notifyListeners();
  }

  /// The server answered [folder]'s pinned order: [applied], or refused (or
  /// dropped). See the class table.
  void settlePinnedOrder(ChatFolder folder, {required bool applied}) {
    final entry = _$orders[folder];
    if (entry == null) return;
    final server = _pinnedIn(_$server.values, folder);
    if (!applied || entry.agrees(server)) {
      _$orders.remove(folder);
      notifyListeners();
      return;
    }
    entry.settledOver = server;
  }

  // --- Chat filters ----------------------------------------------------------

  /// Shows [filters] in place of the server's chat filters from now on, in
  /// place of filters put before; one more write is on its way.
  void putFilters(ChatFilters filters) {
    final writes = (_$filters?.writes ?? 0) + 1;
    _$filters = _FiltersEntry(filters, writes);
    notifyListeners();
  }

  /// The server answered one write of the filters: [applied], or refused
  /// (or dropped). See the class table.
  void settleFilters({required bool applied}) {
    final entry = _$filters;
    if (entry == null) return;
    if (!applied) {
      _$filters = null;
      notifyListeners();
      return;
    }
    entry.writes = entry.writes > 0 ? entry.writes - 1 : 0;
    if (entry.writes > 0) return;
    if (entry.filters == _$serverFilters) {
      _$filters = null;
      notifyListeners();
      return;
    }
    entry.settledOver = _$serverFilters;
  }

  /// The chat filters to show over the server's [server]: the ones put, or
  /// [server]. Remembers [server] for [settleFilters], and lets go of
  /// filters settled that the server's moved past.
  ChatFilters applyFilters(ChatFilters server) {
    _$serverFilters = server;
    final entry = _$filters;
    if (entry == null) return server;
    if (entry.settledOver case final settled?
        when entry.filters == server || settled != server) {
      _$filters = null;
      return server;
    }
    return entry.filters;
  }

  // --- Messages on their way -------------------------------------------------

  /// Shows [top], the newest message of [chat] on its way (or failed), as
  /// the chat's top message while the server's is not newer.
  void putOutgoing(CachedChatId chat, ChatTopMessage top) {
    if (_$outgoing[chat] case _OutgoingEntry(
      top: final shown,
      settledOver: null,
    ) when shown == top) {
      return;
    }
    _$outgoing[chat] = _OutgoingEntry(top);
    notifyListeners();
  }

  /// [chat]'s message on its way was sent: it stays shown until the
  /// server's summary shows it (see the class table).
  void settleOutgoing(CachedChatId chat) {
    final entry = _$outgoing[chat];
    if (entry == null || entry.settledOver != null) return;
    final server = _$server[chat];
    if (entry.agrees(server)) {
      _$outgoing.remove(chat);
      notifyListeners();
      return;
    }
    entry.settledOver = server ?? _absent;
  }

  /// [chat]'s message on its way is gone (cancelled): the server's top
  /// message shows again at once.
  void withdrawOutgoing(CachedChatId chat) {
    if (_$outgoing.remove(chat) != null) notifyListeners();
  }

  /// [server]'s chats with the pending changes over them, in the server's
  /// order before the caller sorts them. Remembers [server] for [settle],
  /// and lets go of the settled changes the server's summaries moved past.
  List<ChatSummary> apply(Iterable<ChatSummary> server) {
    final byChat = {for (final summary in server) summary.chat: summary};
    _$server = byChat;
    _$entries.removeWhere((key, entry) {
      // A read mark only rises: once the server's reaches a read up to,
      // nothing can take it back, settled or not.
      if (entry.change case final ChatListLocalChange$ReadUpTo read
          when read.agrees(byChat[key.$1])) {
        return true;
      }
      final settled = entry.settledOver;
      if (settled == null) return false;
      final now = byChat[key.$1];
      return entry.change.agrees(now) || settled != (now ?? _absent);
    });
    var topRank = 0;
    for (final summary in byChat.values) {
      if (summary.pinnedRank case final rank? when rank < topRank) {
        topRank = rank;
      }
    }
    final pins = [
      for (final MapEntry(:key, :value) in _$entries.entries)
        if ((key.$2, value.change) case (
          ChatListLocalSlot.pin,
          ChatListLocalChange$Pinned(pinned: true),
        ))
          (key.$1, value.sequence),
      // Oldest first: each later pin takes a lower rank, so the newest is on
      // top.
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    final rankOf = {
      for (final (index, (chat, _)) in pins.indexed) chat: topRank - 1 - index,
    };
    _$orders.removeWhere((folder, entry) {
      final settled = entry.settledOver;
      if (settled == null) return false;
      final now = _pinnedIn(byChat.values, folder);
      return entry.agrees(now) || !listEquals(settled, now);
    });
    _$outgoing.removeWhere((chat, entry) {
      final settled = entry.settledOver;
      if (settled == null) return false;
      final now = byChat[chat];
      return entry.agrees(now) || settled != (now ?? _absent);
    });
    return _ordered([
      for (final summary in byChat.values) ?_changed(summary, rankOf),
    ]);
  }

  // [chats] with each folder's pending pinned order over their ranks: the
  // folder's pinned chats outside the order first (pinned since, here or on
  // another device), as they were, then the order's, in its order. The
  // ranks the folder's pinned chats held are dealt out again in that
  // sequence, so the other folders' ranks stay where they are.
  List<ChatSummary> _ordered(List<ChatSummary> chats) {
    if (_$orders.isEmpty) return chats;
    final rankOf = <CachedChatId, int>{};
    for (final MapEntry(key: folder, value: entry) in _$orders.entries) {
      final pinned = _pinnedSummariesIn(chats, folder);
      final listed = {...entry.order};
      final present = {for (final chat in pinned) chat.chat};
      final sequence = [
        for (final chat in pinned)
          if (!listed.contains(chat.chat)) chat.chat,
        for (final chat in entry.order)
          if (present.contains(chat)) chat,
      ];
      for (final (index, chat) in sequence.indexed) {
        rankOf[chat] = pinned[index].pinnedRank!;
      }
    }
    return [
      for (final chat in chats)
        switch (rankOf[chat.chat]) {
          final rank? when rank != chat.pinnedRank => chat.copyWith(
            pinnedRank: () => rank,
          ),
          _ => chat,
        },
    ];
  }

  static List<ChatSummary> _pinnedSummariesIn(
    Iterable<ChatSummary> chats,
    ChatFolder folder,
  ) => [
    for (final chat in chats)
      if (chat.folder == folder && chat.pinnedRank != null) chat,
  ]..sort((a, b) => a.pinnedRank!.compareTo(b.pinnedRank!));

  // The pinned chats of [folder] in [chats], by rank.
  static List<CachedChatId> _pinnedIn(
    Iterable<ChatSummary> chats,
    ChatFolder folder,
  ) => [for (final chat in _pinnedSummariesIn(chats, folder)) chat.chat];

  ChatSummary? _changed(ChatSummary summary, Map<CachedChatId, int> rankOf) {
    var result = summary;
    if (_$outgoing[summary.chat] case final entry?
        when entry.showsOver(summary.topMessage)) {
      result = result.copyWith(topMessage: () => entry.top);
    }
    for (final slot in ChatListLocalSlot.values) {
      final change = _$entries[(summary.chat, slot)]?.change;
      switch (change) {
        case null:
          break;
        case ChatListLocalChange$Removed():
          return null;
        case ChatListLocalChange$Read():
          final top = result.topMessage?.id ?? 0;
          result = result.copyWith(
            unreadCount: 0,
            unreadMentions: 0,
            unreadReactions: 0,
            markedUnread: false,
            readInboxMaxId: top > result.readInboxMaxId
                ? top
                : result.readInboxMaxId,
          );
        case ChatListLocalChange$ReadUpTo():
          // The server's top message, not one on its way shown over it.
          result = change.applyTo(result, top: summary.topMessage);
        case ChatListLocalChange$MarkedUnread():
          result = result.copyWith(markedUnread: true);
        case ChatListLocalChange$Pinned(:final pinned):
          result = result.copyWith(
            pinnedRank: () => pinned ? rankOf[summary.chat] : null,
          );
        case ChatListLocalChange$Muted(:final muted):
          result = result.copyWith(muted: muted);
        case ChatListLocalChange$Folder(:final folder):
          result = result.copyWith(folder: folder);
      }
    }
    return result;
  }

  // The server's "no summary" a settled removal was seen over.
  static final ChatSummary _absent = ChatSummary(
    chat: const CachedChatId(''),
    title: '',
  );
}

final class _Entry {
  _Entry(this.change, this.sequence);

  final ChatListLocalChange change;
  final int sequence;

  /// The server's summary when the change was applied, or null while it
  /// is not settled.
  ChatSummary? settledOver;
}

final class _OrderEntry {
  _OrderEntry(this.order);

  final List<CachedChatId> order;

  /// The server's pinned chats of the folder when the order was applied,
  /// or null while it is not settled.
  List<CachedChatId>? settledOver;

  /// Whether the server's pinned chats [server] (by rank) stand in this
  /// order, as far as both name the same chats.
  bool agrees(List<CachedChatId> server) {
    final listed = {...order};
    final named = [
      for (final chat in server)
        if (listed.contains(chat)) chat,
    ];
    final kept = {...named};
    return listEquals(named, [
      for (final chat in order)
        if (kept.contains(chat)) chat,
    ]);
  }
}

final class _FiltersEntry {
  _FiltersEntry(this.filters, this.writes);

  final ChatFilters filters;

  /// The writes put and not answered yet.
  int writes;

  /// The server's filters when the last write was applied, or null while
  /// one is on its way.
  ChatFilters? settledOver;
}

final class _OutgoingEntry {
  _OutgoingEntry(this.top);

  final ChatTopMessage top;

  /// The server's summary when the message was sent, or null while it is
  /// on its way.
  ChatSummary? settledOver;

  /// Whether it shows over the server's top message [server]: a message
  /// that came after it is the chat's newest.
  bool showsOver(ChatTopMessage? server) =>
      server == null || !server.date.isAfter(top.date);

  /// Whether [summary] shows the sent message: its top message is the
  /// user's and at least as new.
  bool agrees(ChatSummary? summary) => switch (summary?.topMessage) {
    final server? => server.outgoing && !server.date.isBefore(top.date),
    null => false,
  };
}
