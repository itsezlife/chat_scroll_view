import 'package:content_model/content_model.dart';

/// An in-memory [PresenceSource] for tests: a scripted server.
///
/// [emit] plays a signal on every live feed; [dropLink] and [restoreLink]
/// play the feed's link going down and coming back. [statuses] answers
/// from [statusOf] (a user missing from it is one the user may not see),
/// [chatOnline] from [onlineOf]. Every request is recorded before it
/// answers; every request fails with [PresenceUnreachable] while
/// [unreachable], or with [failure] when set.
final class FakePresenceSource implements PresenceSource {
  /// A server whose clock reads [serverTime] (by default the start of 2026,
  /// UTC) unless [clock] is given.
  FakePresenceSource({DateTime? serverTime, DateTime Function()? clock})
    : _clock = clock,
      serverTime = serverTime ?? DateTime.utc(2026);

  final DateTime Function()? _clock;

  /// The server's time when no clock was given.
  DateTime serverTime;

  /// The statuses the server answers, by user.
  final Map<UserId, UserStatus> statusOf = {};

  /// The counts the server answers, by chat.
  final Map<CachedChatId, ChatOnline> onlineOf = {};

  /// Whether every request fails with [PresenceUnreachable].
  bool unreachable = false;

  /// When non-null, every request fails with it (the server refusing).
  Exception? failure;

  /// Every [setOnline], in order: true for online.
  final List<bool> onlineCalls = [];

  /// Every [sendAction], in order; a null kind is a cancel.
  final List<({CachedChatId chat, SendActionKind? kind})> sentActions = [];

  /// The users of every [statuses] asked, in order.
  final List<Set<UserId>> statusRequests = [];

  /// The chat of every [chatOnline] asked, in order.
  final List<CachedChatId> onlineRequests = [];

  final List<_Feed> _$feeds = [];

  /// How many live feeds run.
  int get listenerCount => _$feeds.length;

  /// The server's clock now.
  DateTime get now => _clock?.call() ?? serverTime;

  /// Plays [signal] on every live feed.
  void emit(PresenceSignal signal) {
    for (final feed in List.of(_$feeds)) {
      feed.onSignal(signal);
    }
  }

  /// The link of every live feed goes down.
  void dropLink() {
    for (final feed in List.of(_$feeds)) {
      feed.onLink(up: false);
    }
  }

  /// The link of every live feed comes back (a resubscribe).
  void restoreLink() {
    for (final feed in List.of(_$feeds)) {
      feed.onLink(up: true);
    }
  }

  void _check() {
    if (unreachable) throw const PresenceUnreachable('fake: unreachable');
    if (failure case final failure?) throw failure;
  }

  @override
  void Function() listen({
    required void Function(PresenceSignal signal) onSignal,
    required void Function({required bool up}) onLink,
  }) {
    final feed = _Feed(onSignal, onLink);
    _$feeds.add(feed);
    return () => _$feeds.remove(feed);
  }

  @override
  Future<Map<UserId, UserStatus>> statuses(Iterable<UserId> users) async {
    final asked = users.toSet();
    statusRequests.add(asked);
    _check();
    return {for (final user in asked) user: ?statusOf[user]};
  }

  @override
  Future<ChatOnline> chatOnline(CachedChatId chat) async {
    onlineRequests.add(chat);
    _check();
    return onlineOf[chat] ?? const ChatOnline(members: 0, online: 0);
  }

  @override
  Future<DateTime> setOnline({required bool online}) async {
    onlineCalls.add(online);
    _check();
    return now;
  }

  @override
  Future<void> sendAction(CachedChatId chat, SendActionKind? kind) async {
    sentActions.add((chat: chat, kind: kind));
    _check();
  }
}

final class _Feed {
  _Feed(this.onSignal, this.onLink);

  final void Function(PresenceSignal signal) onSignal;
  final void Function({required bool up}) onLink;
}
