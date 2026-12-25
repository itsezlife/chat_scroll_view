import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_session_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source_fake.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/last_seen_privacy.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;

/// One person of the demo account's chats: the peer of a direct chat, or
/// a member of the groups.
@foundation.immutable
final class DemoPeer {
  /// [user], whose first name is [name].
  const DemoPeer(this.user, this.name);

  /// The user.
  final UserId user;

  /// The first name a send action carries.
  final String name;
}

/// The demo server's side of presence ([PresenceSource]), with no backend:
/// the peers of the demo account's chats type, upload and choose stickers,
/// come online and leave, as the debug sheet drives them; the user's own
/// heartbeat and send actions are kept as the server would keep them
/// ([ownStatus], [sentActions]), and the user's "last seen" privacy
/// decides what the peers see of it ([seenByPeers]).
///
/// ## Peers
///
/// | Chat | Who acts |
/// | --- | --- |
/// | a direct chat | its peer (`DemoSyncChat.peer`), named by the chat's title |
/// | a group | [groupPeers] in order: one, two or three of them at once |
/// | a channel, the saved chat | nobody |
///
/// A peer types before it posts ([typeThenPost]): typing for a time from
/// the body's length (40 ms a character, 1.5 to 4 s), then the message,
/// whose arrival clears the typing on the device as any message does. The
/// fake server's armed peer (`DemoServerScript.peer`) types until it posts
/// too. A peer posting while the app is away ("send while away") types
/// unseen: the feed is lost then.
///
/// ## The feed
///
/// Up while the server can be reached ([reachable]) and the feed is not
/// lost ([loseFeed], as a socket dead in the background); back up, every
/// listener hears it resubscribed and asks the statuses again. Requests
/// take [latency] and throw [PresenceUnreachable] while the server cannot
/// be reached.
final class DemoPresence implements PresenceRemote {
  /// The presence of [log]'s chats for [self], reachable while
  /// [reachable] says so.
  DemoPresence({
    required DemoUpdateLog log,
    required this.self,
    DemoChatServer? server,
    foundation.ValueListenable<bool>? reachable,
    this.latency = const Duration(milliseconds: 150),
    this.grant = const Duration(seconds: 70),
    DateTime Function()? now,
  }) : _log = log,
       _server = server,
       _reachable = reachable,
       _now = now ?? DateTime.now {
    reachable?.addListener(_followFeed);
    // The fake server's armed peer types until it posts.
    server?.onPeerWillPost = (chatId) =>
        peersAct(chatId, SendActionKind.typing);
    final now = _now();
    var index = 0;
    for (final chat in log.directory) {
      if (chat.peer case final peer?) {
        _$peers[chat.id] = [DemoPeer(peer, _firstName(chat.title))];
        // The first direct chat's peer is around; the others were seen a
        // while ago, each further back.
        _$status[peer] = index == 0
            ? UserStatus.online(now.add(const Duration(days: 1)))
            : UserStatus.offline(now.subtract(Duration(hours: 3 * index)));
        index++;
      } else if (chat.kind == ChatKind.group) {
        _$peers[chat.id] = groupPeers;
      }
    }
    for (final (i, peer) in groupPeers.indexed) {
      _$status[peer.user] = i == 0
          ? UserStatus.online(now.add(const Duration(days: 1)))
          : UserStatus.offline(now.subtract(Duration(minutes: 20 * (i + 1))));
    }
    _$feedUp = _feedUpNow();
  }

  /// The group members who act in every demo group, in order.
  static const List<DemoPeer> groupPeers = [
    DemoPeer(UserId(DemoSyncChat.firstPeer + 500), 'Anna'),
    DemoPeer(UserId(DemoSyncChat.firstPeer + 501), 'Boris'),
    DemoPeer(UserId(DemoSyncChat.firstPeer + 502), 'Clara'),
  ];

  /// How many members the demo group [chatId] has (the header's count).
  static int membersOf(ChatId chatId) => chatId.length * 7 + 3;

  /// How long a peer types before a body of [length] characters.
  static Duration typingLeadOf(int length) =>
      Duration(milliseconds: (length * 40).clamp(1500, 4000));

  /// The signed-in user.
  final UserId self;

  /// How long each request takes.
  final Duration latency;

  /// How long one heartbeat of the user keeps them online on the server.
  final Duration grant;

  final DemoUpdateLog _log;
  final DemoChatServer? _server;
  final foundation.ValueListenable<bool>? _reachable;
  final DateTime Function() _now;

  final Map<ChatId, List<DemoPeer>> _$peers = {};
  final Map<UserId, UserStatus> _$status = {};
  final List<_Feed> _$feeds = [];
  final List<Timer> _$timers = [];
  bool _$lost = false;
  bool _$feedUp = true;
  bool _$disposed = false;

  /// What a group's typer posted last, by chat: the sender a group message
  /// of the demo's one peer name is heard from ([userOf]).
  final Map<ChatId, UserId> _$lastPoster = {};

  // --- What the server keeps of the user ------------------------------------

  /// The user's own status as the server keeps it: online until the end of
  /// the last heartbeat's grant, or offline since the last offline.
  final foundation.ValueNotifier<UserStatus?> ownStatus =
      foundation.ValueNotifier(null);

  /// The user's last seen privacy as the server keeps it.
  final foundation.ValueNotifier<LastSeenPrivacy> privacy =
      foundation.ValueNotifier(LastSeenPrivacy.everybody);

  /// Every send action of the user the server heard, in order (a null kind
  /// is a cancel); the throttle's effect, for the debug sheet and tests.
  final List<({CachedChatId chat, SendActionKind? kind})> sentActions = [];

  /// Notifies on every heartbeat and send action of the user.
  final foundation.ValueNotifier<int> ownRevision = foundation.ValueNotifier(0);

  /// How many heartbeats the server heard (online and offline).
  int heartbeats = 0;

  /// The user's status as a peer sees it now: exact while the user shows
  /// it, a bucket while they hide it.
  UserStatus? get seenByPeers {
    final status = ownStatus.value;
    if (status == null || privacy.value == LastSeenPrivacy.everybody) {
      return status;
    }
    return const UserStatus.recently();
  }

  @override
  Future<void> setPrivacy(LastSeenPrivacy value) async {
    await _answer();
    privacy.value = value;
    ownRevision.value++;
  }

  // --- PresenceSource --------------------------------------------------------

  @override
  void Function() listen({
    required void Function(PresenceSignal signal) onSignal,
    required void Function({required bool up}) onLink,
  }) {
    final feed = _Feed(onSignal, onLink);
    _$feeds.add(feed);
    return () {
      feed.stopped = true;
      _$feeds.remove(feed);
    };
  }

  @override
  Future<Map<UserId, UserStatus>> statuses(Iterable<UserId> users) async {
    final asked = users.toSet();
    await _answer();
    return {for (final user in asked) user: ?_$status[user]};
  }

  @override
  Future<ChatOnline> chatOnline(CachedChatId chat) async {
    await _answer();
    final now = _now();
    final peers = peersOf(ChatId.ofAccount(chat));
    final online = peers.where((peer) => _isOnline(peer.user, now)).length;
    final own = switch (ownStatus.value) {
      UserStatus$Online(:final until) when until.isAfter(now) => 1,
      _ => 0,
    };
    final members = membersOf(ChatId.ofAccount(chat));
    return ChatOnline(
      members: members,
      online: (online + own).clamp(0, members),
    );
  }

  @override
  Future<DateTime> setOnline({required bool online}) async {
    await _answer();
    final now = _now();
    heartbeats++;
    ownStatus.value = online
        ? UserStatus.online(now.add(grant))
        : UserStatus.offline(now);
    ownRevision.value++;
    return now;
  }

  @override
  Future<void> sendAction(CachedChatId chat, SendActionKind? kind) async {
    await _answer();
    sentActions.add((chat: chat, kind: kind));
    ownRevision.value++;
  }

  Future<void> _answer() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (!reachable) throw const PresenceUnreachable('demo: offline');
  }

  // --- Driving the peers ------------------------------------------------------

  /// Whether the server can be reached now.
  bool get reachable => _reachable?.value ?? true;

  /// Whether the live feed is up.
  bool get feedUp => _$feedUp;

  /// The peers who act in [chatId], in order; empty for nobody.
  List<DemoPeer> peersOf(ChatId chatId) => _$peers[chatId] ?? const [];

  /// The user [message] of [chat] came from: the user themselves, the direct
  /// chat's peer, or the group typer who posted last (the server's peers all
  /// post under one name); null for nobody known.
  @override
  UserId? userOf(CachedChatId chat, CachedMessage message) {
    if (AccountSession$Fake.idOf(message.sender) case final own?) return own;
    final id = ChatId.ofAccount(chat);
    final peers = peersOf(id);
    if (peers.isEmpty) return null;
    return _$lastPoster[id] ?? (peers.length == 1 ? peers.single.user : null);
  }

  /// The first [count] peers of [chatId] (at most three) start [kind] now;
  /// it lives on the device as any send action does unless refreshed.
  void peersAct(ChatId chatId, SendActionKind kind, {int count = 1}) {
    for (final peer in peersOf(chatId).take(count)) {
      _emit(
        PresenceSignal.action(
          SendAction(
            chat: chatId,
            user: peer.user,
            name: peer.name,
            kind: kind,
          ),
        ),
      );
    }
  }

  /// Every peer of [chatId] stops acting (a cancel each).
  void peersStop(ChatId chatId) {
    for (final peer in peersOf(chatId)) {
      _emit(PresenceSignal.cancel(chatId, peer.user));
    }
  }

  /// The first peer of [chatId] (the [index]th in a group) types [body],
  /// then posts it: typing for [typingLeadOf] its length, sent again every
  /// 5 s while it lasts, then the message.
  void typeThenPost(ChatId chatId, String body, {int index = 0}) {
    final peers = peersOf(chatId);
    if (peers.isEmpty) {
      _log.postPeer(chatId, body: body);
      return;
    }
    final peer = peers[index.clamp(0, peers.length - 1)];
    final lead = typingLeadOf(body.length);
    const refresh = Duration(seconds: 5);
    void type() => _emit(
      PresenceSignal.action(
        SendAction(
          chat: chatId,
          user: peer.user,
          name: peer.name,
          kind: SendActionKind.typing,
        ),
      ),
    );
    type();
    for (var at = refresh; at < lead; at += refresh) {
      _later(at, type);
    }
    _later(lead, () {
      _$lastPoster[chatId] = peer.user;
      _log.postPeer(chatId, body: body);
    });
  }

  /// [user] comes online (a grant the server renews while it stays).
  void peerOnline(UserId user) =>
      _setStatus(user, UserStatus.online(_now().add(const Duration(days: 1))));

  /// [user] leaves, last seen [ago] (now by default).
  void peerOffline(UserId user, {Duration ago = Duration.zero}) =>
      _setStatus(user, UserStatus.offline(_now().subtract(ago)));

  /// The status the server keeps of [user]; null for a user it does not
  /// know.
  UserStatus? statusOf(UserId user) => _$status[user];

  void _setStatus(UserId user, UserStatus status) {
    _$status[user] = status;
    _emit(PresenceSignal.status(user, status));
  }

  bool _isOnline(UserId user, DateTime now) => switch (_$status[user]) {
    UserStatus$Online(:final until) => until.isAfter(now),
    _ => false,
  };

  // --- The feed --------------------------------------------------------------

  /// The live feed dies (a socket lost in the background): signals stop
  /// arriving until [restoreFeed].
  void loseFeed() {
    _$lost = true;
    _followFeed();
  }

  /// The live feed is back: every listener hears it resubscribed.
  void restoreFeed() {
    _$lost = false;
    _followFeed();
  }

  bool _feedUpNow() => reachable && !_$lost;

  void _followFeed() {
    if (_$disposed) return;
    final up = _feedUpNow();
    if (up == _$feedUp) return;
    _$feedUp = up;
    for (final feed in List.of(_$feeds)) {
      if (!feed.stopped) feed.onLink(up: up);
    }
  }

  void _emit(PresenceSignal signal) {
    if (_$disposed || !_$feedUp) return;
    for (final feed in List.of(_$feeds)) {
      if (!feed.stopped) feed.onSignal(signal);
    }
  }

  void _later(Duration wait, void Function() run) {
    late final Timer timer;
    timer = Timer(wait, () {
      _$timers.remove(timer);
      if (!_$disposed) run();
    });
    _$timers.add(timer);
  }

  static String _firstName(String title) => title.split(' ').first;

  /// Stops the timers and the feeds.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _reachable?.removeListener(_followFeed);
    _server?.onPeerWillPost = null;
    for (final timer in _$timers) {
      timer.cancel();
    }
    _$feeds.clear();
    ownStatus.dispose();
    privacy.dispose();
    ownRevision.dispose();
  }
}

final class _Feed {
  _Feed(this.onSignal, this.onLink);

  final void Function(PresenceSignal signal) onSignal;
  final void Function({required bool up}) onLink;
  bool stopped = false;
}
