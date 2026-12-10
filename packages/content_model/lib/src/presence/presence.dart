import 'dart:async';
import 'dart:collection';

import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/presence/own_presence.dart';
import 'package:content_model/src/presence/presence_policy.dart';
import 'package:content_model/src/presence/presence_signal.dart';
import 'package:content_model/src/presence/presence_source.dart';
import 'package:content_model/src/presence/send_action.dart';
import 'package:content_model/src/presence/send_action_throttle.dart';
import 'package:content_model/src/presence/user_status.dart';
import 'package:listen/listen.dart';

/// Who is here and what they are doing, for one account: the send actions
/// alive in each chat, the statuses of the users the screens show, the
/// online counts of the groups open, and the device's own status and send
/// actions ([own], [sends]).
///
/// Nothing of it is stored. One per account, made by the host beside the
/// account's sync and fed the app's lifecycle ([shown], [hidden]). It starts
/// hidden and listens to [PresenceSource.listen] from the start.
///
/// ## Received actions (per chat)
///
/// | State | Trigger | Effect |
/// | --- | --- | --- |
/// | none | action of u | [u]; lives [PresencePolicy.lifeOf] from now |
/// | u acting | the same action again | its life starts again; not heard |
/// | u acting | another kind from u | the kind replaced in place |
/// | u acting | an action of v | [u, v]: first heard first |
/// | u acting | a cancel from u, [heardMessage] of u | u removed |
/// | u acting | u's life passes | u removed |
/// | any | [hidden]; the feed back after a drop | cleared: nothing can refresh them meanwhile |
/// | any | an action of the signed-in user | ignored |
///
/// ## Statuses (per user)
///
/// | State | Trigger | Effect |
/// | --- | --- | --- |
/// | unknown | [watchUsers] | asked, one request for every user watched in the same turn |
/// | any | a status pushed | it |
/// | online until t | t passes (server time) | offline, last seen at t |
/// | hidden (a bucket) | u's action or [heardMessage] of u | online for [PresencePolicy.inferredOnline], then the bucket again |
/// | any | [shown] after [hidden]; the feed back after a drop | every watched user asked again, in one request |
///
/// ## Group online counts (per chat)
///
/// | State | Trigger | Effect |
/// | --- | --- | --- |
/// | not watched | [watchChat] | asked now and every [PresencePolicy.groupOnlinePoll] while shown |
/// | watched | [hidden] | the poll stops |
/// | watched | [shown]; the feed back after a drop | asked now; the poll starts again |
///
/// Each part's value is its own listenable ([activityOf], [statusOf],
/// [onlineOf]), so a typing chat rebuilds its own row only.
final class Presence {
  /// The presence of [self], over [source].
  ///
  /// [canSendActions] is the host's capability check for [userActed] (a
  /// chat the user cannot write to, a message being edited); every chat
  /// when null. [onFailure] hears a request the server refused (an
  /// unreachable one is not news: the next trigger asks again).
  Presence({
    required PresenceSource source,
    required this.self,
    this.policy = PresencePolicy.standard,
    DateTime Function()? now,
    bool Function(CachedChatId chat)? canSendActions,
    void Function(Object error, StackTrace stackTrace)? onFailure,
  }) : _source = source,
       _now = now ?? DateTime.now,
       _onFailure = onFailure {
    own = OwnPresence(
      send: source.setOnline,
      policy: policy,
      now: _now,
      onServerTime: _serverTime,
      onFailure: onFailure,
    );
    sends = SendActionThrottle(
      send: source.sendAction,
      policy: policy,
      now: _now,
      canSend: canSendActions,
      onFailure: onFailure,
    );
    _$stop = source.listen(onSignal: _signal, onLink: _link);
  }

  /// The signed-in user: their own actions echoed back are ignored.
  final UserId self;

  /// The timings.
  final PresencePolicy policy;

  /// The device's own status.
  late final OwnPresence own;

  /// The device's own send actions.
  late final SendActionThrottle sends;

  final PresenceSource _source;
  final DateTime Function() _now;
  final void Function(Object error, StackTrace stackTrace)? _onFailure;

  late final void Function() _$stop;
  bool _$shown = false;
  bool _$linkDown = false;
  bool _$disposed = false;

  /// The server's clock minus the device's.
  Duration _$offset = Duration.zero;

  /// The server's clock minus the device's, from the last answer that
  /// carried the server's time.
  Duration get serverOffset => _$offset;

  /// The server's time now.
  DateTime get serverNow => _now().add(_$offset);

  /// Whether the app is shown.
  bool get isShown => _$shown;

  // ---------------------------------------------------------------------
  // Received actions
  // ---------------------------------------------------------------------

  final Map<CachedChatId, _ChatActions> _$chats = {};

  /// The send actions alive in [chat].
  ValueListenable<ChatActivity> activityOf(CachedChatId chat) =>
      _actions(chat).value;

  _ChatActions _actions(CachedChatId chat) =>
      _$chats.putIfAbsent(chat, _ChatActions.new);

  /// A message from [user] in [chat] was committed: what they were doing
  /// there led to it. The host calls this for every incoming message.
  void heardMessage(CachedChatId chat, UserId user) {
    if (_$disposed) return;
    if (_$chats[chat] case final actions?) {
      if (actions.live.remove(user) != null) _publish(chat, actions);
    }
    _inferOnline(user);
  }

  void _signal(PresenceSignal signal) {
    if (_$disposed) return;
    switch (signal) {
      case PresenceSignal$Action(:final action):
        if (action.user == self) return;
        _heardAction(action);
      case PresenceSignal$Cancel(:final chat, :final user):
        if (_$chats[chat] case final actions?) {
          if (actions.live.remove(user) != null) _publish(chat, actions);
        }
      case PresenceSignal$Status(:final user, :final status):
        _$server[user] = status;
        _refreshStatus(user);
    }
  }

  void _heardAction(SendAction action) {
    final actions = _actions(action.chat);
    final expires = _now().add(policy.lifeOf(action.kind));
    final live = actions.live[action.user];
    actions.live[action.user] = (action: action, expires: expires);
    if (live?.action != action) {
      _publish(action.chat, actions);
    } else {
      _armChat(action.chat, actions);
    }
    _inferOnline(action.user);
  }

  void _publish(CachedChatId chat, _ChatActions actions) {
    actions.value.value = switch (actions.live) {
      final live when live.isEmpty => ChatActivity.none,
      final live => ChatActivity([
        for (final entry in live.values) entry.action,
      ]),
    };
    _armChat(chat, actions);
  }

  // One timer per chat, at its earliest expiry.
  void _armChat(CachedChatId chat, _ChatActions actions) {
    actions.timer?.cancel();
    actions.timer = null;
    if (actions.live.isEmpty) return;
    final first = actions.live.values
        .map((entry) => entry.expires)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final wait = first.difference(_now());
    actions.timer = Timer(wait.isNegative ? Duration.zero : wait, () {
      actions.timer = null;
      final now = _now();
      actions.live.removeWhere((_, entry) => !entry.expires.isAfter(now));
      _publish(chat, actions);
    });
  }

  void _clearActions() {
    for (final MapEntry(key: chat, value: actions) in _$chats.entries) {
      if (actions.live.isEmpty) continue;
      actions.live.clear();
      _publish(chat, actions);
    }
  }

  // ---------------------------------------------------------------------
  // Statuses
  // ---------------------------------------------------------------------

  /// The statuses the server gave, by user.
  final Map<UserId, UserStatus> _$server = {};

  /// Until when (device time) a hidden user reads online after an action.
  final Map<UserId, DateTime> _$inferredUntil = {};
  final Map<UserId, ValueNotifier<UserStatus?>> _$statuses = {};
  final Map<UserId, Timer> _$statusTimers = {};
  final Map<UserId, int> _$watchedUsers = {};
  final Set<UserId> _$toFetch = {};
  bool _$fetchQueued = false;

  /// [user]'s status as it reads now: null until the server gave one.
  ///
  /// An online whose grant ended reads offline at its end; a hidden user
  /// heard acting reads online for a while.
  ValueListenable<UserStatus?> statusOf(UserId user) => _statusNotifier(user);

  ValueNotifier<UserStatus?> _statusNotifier(UserId user) =>
      _$statuses.putIfAbsent(user, () => ValueNotifier(_shownStatus(user)));

  /// Watches [users] (the peers of the direct chats a list shows, an open
  /// chat's peer): asked now when not watched yet, and again whenever a
  /// status may have been missed. The returned function ends this watch;
  /// calling it again does nothing.
  void Function() watchUsers(Iterable<UserId> users) {
    final watched = users.toSet();
    for (final user in watched) {
      final count = _$watchedUsers[user] ?? 0;
      _$watchedUsers[user] = count + 1;
      if (count == 0) _$toFetch.add(user);
    }
    _queueFetch();
    var released = false;
    return () {
      if (released) return;
      released = true;
      for (final user in watched) {
        final count = (_$watchedUsers[user] ?? 1) - 1;
        if (count <= 0) {
          _$watchedUsers.remove(user);
        } else {
          _$watchedUsers[user] = count;
        }
      }
    };
  }

  // Every watch of the same turn goes in one request.
  void _queueFetch() {
    if (_$fetchQueued || _$toFetch.isEmpty || _$disposed) return;
    _$fetchQueued = true;
    scheduleMicrotask(() {
      _$fetchQueued = false;
      if (_$disposed || _$toFetch.isEmpty) return;
      final users = _$toFetch.toSet();
      _$toFetch.clear();
      unawaited(_fetchStatuses(users));
    });
  }

  Future<void> _fetchStatuses(Set<UserId> users) async {
    try {
      final statuses = await _source.statuses(users);
      if (_$disposed) return;
      for (final MapEntry(key: user, value: status) in statuses.entries) {
        _$server[user] = status;
        _refreshStatus(user);
      }
    } on Object catch (error, stackTrace) {
      if (_$disposed) return;
      if (error is! PresenceUnreachable) _onFailure?.call(error, stackTrace);
    }
  }

  void _refetchWatched() {
    _$toFetch.addAll(_$watchedUsers.keys);
    _queueFetch();
  }

  void _inferOnline(UserId user) {
    if (user == self) return;
    _$inferredUntil[user] = _now().add(policy.inferredOnline);
    _refreshStatus(user);
  }

  UserStatus? _shownStatus(UserId user) {
    final server = _$server[user];
    final now = _now();
    if (server != null && server.isHidden) {
      if (_$inferredUntil[user] case final until? when until.isAfter(now)) {
        return UserStatus.online(until.add(_$offset));
      }
      return server;
    }
    if (server case UserStatus$Online(
      :final until,
    ) when !until.isAfter(now.add(_$offset))) {
      return UserStatus.offline(until);
    }
    return server;
  }

  // Shows [user]'s status as it reads now and arms one timer at the next
  // moment it reads otherwise: the end of an online grant, or of an
  // inferred online.
  void _refreshStatus(UserId user) {
    if (_$disposed) return;
    _$statusTimers.remove(user)?.cancel();
    if (_$statuses[user] case final notifier?) {
      notifier.value = _shownStatus(user);
    }
    final now = _now();
    DateTime? next;
    final server = _$server[user];
    if (server case UserStatus$Online(:final until)) {
      final local = until.subtract(_$offset);
      if (local.isAfter(now)) next = local;
    }
    if (server != null && server.isHidden) {
      if (_$inferredUntil[user] case final until? when until.isAfter(now)) {
        next = until;
      }
    }
    if (_$inferredUntil[user] case final until? when !until.isAfter(now)) {
      _$inferredUntil.remove(user);
    }
    if (next == null) return;
    _$statusTimers[user] = Timer(next.difference(now), () {
      _$statusTimers.remove(user);
      _refreshStatus(user);
    });
  }

  void _serverTime(DateTime server, DateTime local) {
    final offset = server.difference(local);
    if (offset == _$offset) return;
    _$offset = offset;
    final users = {..._$server.keys, ..._$inferredUntil.keys};
    users.forEach(_refreshStatus);
  }

  // ---------------------------------------------------------------------
  // Group online counts
  // ---------------------------------------------------------------------

  final Map<CachedChatId, ValueNotifier<ChatOnline?>> _$online = {};
  final Map<CachedChatId, int> _$watchedChats = {};
  final Map<CachedChatId, Timer> _$polls = {};

  /// The member and online counts of the group [chat]: null until asked.
  ValueListenable<ChatOnline?> onlineOf(CachedChatId chat) =>
      _$online.putIfAbsent(chat, () => ValueNotifier(null));

  /// Watches the group [chat] (its chat is open): its counts asked now and
  /// polled while the app is shown. The returned function ends this watch;
  /// calling it again does nothing.
  void Function() watchChat(CachedChatId chat) {
    final count = _$watchedChats[chat] ?? 0;
    _$watchedChats[chat] = count + 1;
    if (count == 0 && _$shown) _startPoll(chat);
    var released = false;
    return () {
      if (released) return;
      released = true;
      final count = (_$watchedChats[chat] ?? 1) - 1;
      if (count > 0) {
        _$watchedChats[chat] = count;
        return;
      }
      _$watchedChats.remove(chat);
      _$polls.remove(chat)?.cancel();
    };
  }

  void _startPoll(CachedChatId chat) {
    _$polls.remove(chat)?.cancel();
    unawaited(_fetchOnline(chat));
    _$polls[chat] = Timer.periodic(
      policy.groupOnlinePoll,
      (_) => unawaited(_fetchOnline(chat)),
    );
  }

  void _stopPolls() {
    for (final poll in _$polls.values) {
      poll.cancel();
    }
    _$polls.clear();
  }

  void _restartPolls() {
    _stopPolls();
    if (!_$shown) return;
    _$watchedChats.keys.forEach(_startPoll);
  }

  Future<void> _fetchOnline(CachedChatId chat) async {
    try {
      final online = await _source.chatOnline(chat);
      if (_$disposed) return;
      (_$online[chat] ??= ValueNotifier(null)).value = online;
    } on Object catch (error, stackTrace) {
      if (_$disposed) return;
      if (error is! PresenceUnreachable) _onFailure?.call(error, stackTrace);
    }
  }

  // ---------------------------------------------------------------------
  // Own actions
  // ---------------------------------------------------------------------

  /// The user does [kind] in [chat] now; [peer] is a direct chat's other
  /// user. Not sent to a peer that has not been online for
  /// [PresencePolicy.quietPeerAfter] (or hides a last seen longer ago than
  /// recently): nobody is looking.
  void userActed(CachedChatId chat, SendActionKind kind, {UserId? peer}) {
    if (_$disposed) return;
    if (peer != null && _quiet(peer)) return;
    sends.userActed(chat, kind);
  }

  /// The user stopped acting in [chat]; see [SendActionThrottle.userStopped].
  void userStopped(CachedChatId chat) {
    if (_$disposed) return;
    sends.userStopped(chat);
  }

  /// The user sent a message to [chat]; see [SendActionThrottle.messageSent].
  void messageSent(CachedChatId chat) {
    if (_$disposed) return;
    sends.messageSent(chat);
  }

  bool _quiet(UserId peer) => switch (_shownStatus(peer)) {
    UserStatus$Offline(:final lastSeen) =>
      serverNow.difference(lastSeen) > policy.quietPeerAfter,
    UserStatus$WithinWeek() ||
    UserStatus$WithinMonth() ||
    UserStatus$LongAgo() => true,
    _ => false,
  };

  // ---------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------

  /// The app came to the front: online, and every status and count that
  /// may have been missed while hidden asked again.
  void shown() {
    if (_$disposed || _$shown) return;
    _$shown = true;
    own.shown();
    _refetchWatched();
    _restartPolls();
  }

  /// The app went to the background: every action heard is forgotten (the
  /// feed may die and nothing would expire them on time), the user's own
  /// stop, and offline after the policy's delay.
  void hidden() {
    if (_$disposed || !_$shown) return;
    _$shown = false;
    _clearActions();
    sends.stopAll();
    _stopPolls();
    own.hidden();
  }

  /// The user did something in the app; see [OwnPresence.userActive].
  void userActive() {
    if (_$disposed) return;
    own.userActive();
  }

  void _link({required bool up}) {
    if (_$disposed) return;
    if (!up) {
      _$linkDown = true;
      return;
    }
    if (!_$linkDown) return;
    _$linkDown = false;
    // Back after a drop: anything said meanwhile is lost.
    _clearActions();
    own.linkUp();
    _refetchWatched();
    _restartPolls();
  }

  /// Stops the feed, every timer and every listenable; silent after.
  /// Sends nothing.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$stop();
    own.dispose();
    for (final actions in _$chats.values) {
      actions.timer?.cancel();
      actions.value.dispose();
    }
    for (final timer in _$statusTimers.values) {
      timer.cancel();
    }
    for (final notifier in _$statuses.values) {
      notifier.dispose();
    }
    for (final notifier in _$online.values) {
      notifier.dispose();
    }
    _stopPolls();
  }
}

/// The actions alive in one chat, by user in first-heard order, with the
/// value its listeners read and its expiry timer.
final class _ChatActions {
  final LinkedHashMap<UserId, ({SendAction action, DateTime expires})> live =
      LinkedHashMap();
  final ValueNotifier<ChatActivity> value = ValueNotifier(ChatActivity.none);
  Timer? timer;
}
