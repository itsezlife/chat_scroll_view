import 'package:chat_outbox/src/message/outgoing_ids.dart';

/// The time an outgoing message shows: the server's clock as this device
/// reckons it while the message is pending, and the server's date once the
/// server stores it.
///
/// One per app, fed by the host: [observeServerTime] with each server
/// answer that carries the server's time, [observeMessage] with each server
/// message's date it learns of (fetched, delivered, or the date a send's
/// answer stored); the host stamps a send with [stamp] and keeps the stamp
/// in its message model, so the row shows the same time after a restart,
/// and on confirm shows the date [confirm] answers.
///
/// **The clock.** Until a server time is heard it reads the device's wall
/// clock. The first answer to a request syncs it to the middle of the
/// round trip, up or down; from then it runs on the device's monotonic
/// time, so a change of the wall clock (the user's, a time zone, a network
/// time fix) does not move it. A server date later than it raises it, since
/// a server never dates a message after its own now; an older one (a
/// replayed send's stored date, an old message) moves it not.
///
/// | Clock | Heard | [now] |
/// | --- | --- | --- |
/// | unsynced | nothing | the device's wall clock |
/// | unsynced | an answer of `d`, asked at `r`, heard at `h` | `d + (h − r) / 2` |
/// | synced | time passes | moves by the monotonic time only |
/// | any | a server date after [now] | raised to it |
/// | synced | an answer dated before its asking, or an older date | unchanged |
///
/// **Stamps and dates.** A send is stamped [now], never before its chat's
/// newest server message nor the chat's previous stamp, so a pending row
/// never reads older than the row above it. The confirmed message takes
/// the server's date ([confirm]): a row stamped before midnight and stored
/// after it moves under the next day, and the rows still pending after it
/// show at least that date ([shown]).
///
/// Times are UTC.
final class OutgoingClock {
  /// A clock over the device's wall clock [deviceNow] and its monotonic
  /// [elapsed] time (a running `Stopwatch` unless given).
  OutgoingClock({
    DateTime Function() deviceNow = DateTime.now,
    Duration Function()? elapsed,
  }) : _deviceNow = deviceNow,
       _elapsed = elapsed ?? _monotonic();

  static Duration Function() _monotonic() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  final DateTime Function() _deviceNow;
  final Duration Function() _elapsed;

  /// The server's time at the monotonic instant [_syncedElapsed]; null
  /// until synced.
  DateTime? _synced;
  Duration _syncedElapsed = Duration.zero;

  /// Each chat's newest server message date heard of.
  final Map<ChatId, DateTime> _$newest = {};

  /// Each chat's latest stamp.
  final Map<ChatId, DateTime> _$stamps = {};

  /// Whether a server time has been heard: [now] runs on the server's clock.
  bool get isSynced => _synced != null;

  /// The server's time now, as this device reckons it.
  DateTime now() => switch (_synced) {
    final synced? => synced.add(_elapsed() - _syncedElapsed),
    null => _deviceNow().toUtc(),
  };

  /// Learns the server's clock from [serverTime], a time the server
  /// answered with: its own time, or the date it stored a message at.
  ///
  /// [requestedAt] is [now] read when the request went out, for an answer
  /// that dates the request's own handling (a send stored now): the first
  /// such answer syncs the clock to the middle of its round trip, up or
  /// down. Without it [serverTime] only raises the clock; see the class.
  void observeServerTime(DateTime serverTime, {DateTime? requestedAt}) {
    final server = serverTime.toUtc();
    final heard = now();
    if (requestedAt != null && !isSynced) {
      final trip = heard.difference(requestedAt.toUtc());
      _sync(server.add(trip.isNegative ? Duration.zero : trip ~/ 2));
      return;
    }
    if (server.isAfter(heard)) _sync(server);
  }

  /// [chatId] holds a server message dated [at]: its newest, when it is
  /// the latest heard there. The date raises the clock too
  /// ([observeServerTime]).
  void observeMessage(ChatId chatId, DateTime at) {
    final date = at.toUtc();
    if (_$newest[chatId] case final newest? when !date.isAfter(newest)) {
      return;
    }
    _$newest[chatId] = date;
    observeServerTime(date);
  }

  /// The date of [chatId]'s newest server message heard of; null for none.
  DateTime? newestIn(ChatId chatId) => _$newest[chatId];

  /// The time a message sent to [chatId] now shows until the server stores
  /// it: [now], raised to the chat's newest server message and its previous
  /// stamp. The host keeps it with the message.
  DateTime stamp(ChatId chatId) {
    var at = now();
    for (final floor in [_$newest[chatId], _$stamps[chatId]]) {
      if (floor != null && floor.isAfter(at)) at = floor;
    }
    return _$stamps[chatId] = at;
  }

  /// The date a message of [chatId] stamped [stamped] takes once the server
  /// stored it: the server's [serverDate] when its answer gave one (then
  /// the chat's newest), else the stamp.
  DateTime confirm(
    ChatId chatId, {
    required DateTime stamped,
    DateTime? serverDate,
  }) {
    if (serverDate == null) return stamped.toUtc();
    observeMessage(chatId, serverDate);
    return serverDate.toUtc();
  }

  /// The time a message of [chatId] still pending, stamped [stamped], shows
  /// now: raised to the chat's newest server message, which a confirm of a
  /// message before it may have moved past it.
  DateTime shown(ChatId chatId, DateTime stamped) {
    final at = stamped.toUtc();
    return switch (_$newest[chatId]) {
      final newest? when newest.isAfter(at) => newest,
      _ => at,
    };
  }

  void _sync(DateTime server) {
    _synced = server;
    _syncedElapsed = _elapsed();
  }
}
