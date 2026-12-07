import 'package:chat_outbox/chat_outbox.dart';
import 'package:flutter_test/flutter_test.dart';

/// A device whose wall clock and monotonic clock the test moves.
final class _Device {
  _Device(this.wall);

  DateTime wall;
  Duration elapsed = Duration.zero;

  /// Both clocks run [by].
  void run(Duration by) {
    wall = wall.add(by);
    elapsed += by;
  }

  OutgoingClock clock() =>
      OutgoingClock(deviceNow: () => wall, elapsed: () => elapsed);
}

DateTime _t(int hour, int minute, [int second = 0, int ms = 0]) =>
    DateTime.utc(2026, 12, 1, hour, minute, second, ms);

const ChatId _a = ChatId('a');
const ChatId _b = ChatId('b');

void main() {
  group('server time', () {
    // | Clock | Heard | now() |
    // | --- | --- | --- |
    // | unsynced | nothing | the device's wall clock |
    // | unsynced | an answer of d, asked at r, heard at h | d + (h − r) / 2 |
    // | unsynced, the device ahead | an answer before the device's time | lowered to it |
    // | synced | time passes, the wall clock jumps | moves by the monotonic time only |
    // | synced | an answer older than its asking (a replay) | unchanged |
    // | synced | a server date ahead of now() | raised to it |
    // | synced | an older server date | unchanged |
    test('unsynced, it reads the device', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock();
      expect(clock.now(), _t(12, 0));
      expect(clock.isSynced, isFalse);
      device.run(const Duration(seconds: 3));
      expect(clock.now(), _t(12, 0, 3));
    });

    test('an answer syncs it to the middle of its round trip', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock();
      final asked = clock.now();
      device.run(const Duration(seconds: 2));
      clock.observeServerTime(_t(12, 5), requestedAt: asked);
      expect(clock.isSynced, isTrue);
      expect(clock.now(), _t(12, 5, 1));
    });

    test('a device ahead of the server is set back by the first answer', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock();
      final asked = clock.now();
      clock.observeServerTime(_t(11, 55), requestedAt: asked);
      expect(clock.now(), _t(11, 55));
    });

    test('synced, it runs on monotonic time: a wall clock jump moves it '
        'not', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock();
      clock.observeServerTime(_t(12, 5), requestedAt: clock.now());
      device
        ..run(const Duration(seconds: 10))
        ..wall = device.wall.add(const Duration(hours: 1));
      expect(clock.now(), _t(12, 5, 10));
    });

    test('synced, an answer older than its asking (a replay of an earlier '
        'send) moves it not', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock();
      clock.observeServerTime(_t(12, 5), requestedAt: clock.now());
      device.run(const Duration(minutes: 1));
      clock.observeServerTime(_t(12, 2), requestedAt: clock.now());
      expect(clock.now(), _t(12, 6));
    });

    test('synced, a server date ahead of it raises it; an older one moves '
        'it not', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock();
      clock
        ..observeServerTime(_t(12, 5), requestedAt: clock.now())
        ..observeServerTime(_t(12, 7));
      expect(clock.now(), _t(12, 7));
      clock.observeServerTime(_t(11, 0));
      expect(clock.now(), _t(12, 7));
    });

    test('unsynced, a date with no asking only raises it', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock();
      clock.observeServerTime(_t(11, 0));
      expect(clock.now(), _t(12, 0));
      expect(clock.isSynced, isFalse);
      clock.observeServerTime(_t(12, 30));
      expect(clock.now(), _t(12, 30));
      expect(clock.isSynced, isTrue);
    });
  });

  group('stamps', () {
    // | Chat | Trigger | stamp |
    // | --- | --- | --- |
    // | newest server message older than now() | a send | now() |
    // | newest server message ahead of now() (heard as a date) | a send | that message's date |
    // | a stamp at this instant already | a second send | not before the first |
    // | another chat's newer message | a send | this chat's own newest only |
    test('a send is stamped now', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock()..observeMessage(_a, _t(11, 0));
      expect(clock.stamp(_a), _t(12, 0));
    });

    test('a send is never stamped before the chat\'s newest message', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock()..observeMessage(_a, _t(12, 3));
      expect(clock.stamp(_a), _t(12, 3));
      expect(clock.newestIn(_a), _t(12, 3));
    });

    test('stamps of one chat never go back', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock();
      final first = clock.stamp(_a);
      device.wall = _t(11, 0);
      expect(clock.stamp(_a).isBefore(first), isFalse);
    });

    test('each chat clamps to its own newest message', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock()
        ..observeMessage(_b, _t(12, 3))
        ..observeMessage(_a, _t(11, 0));
      // The b message raised the clock itself: a server date is never in
      // the server's future.
      expect(clock.stamp(_a), _t(12, 3));
      device.run(const Duration(minutes: 1));
      expect(clock.stamp(_a), _t(12, 4));
    });
  });

  group('confirm', () {
    // | The answer | confirm | Later pending rows (shown) |
    // | --- | --- | --- |
    // | a server date | that date, the chat's newest from now | raised to it when stamped before it |
    // | no server date | the stamp | unchanged |
    // | a server date past midnight, stamped before it | the next day's date | raised past midnight too |
    test('a confirmed message takes the server date', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock();
      final stamped = clock.stamp(_a);
      final pending = clock.stamp(_a);
      final date = clock.confirm(_a, stamped: stamped, serverDate: _t(12, 2));
      expect(date, _t(12, 2));
      expect(clock.newestIn(_a), _t(12, 2));
      expect(clock.shown(_a, pending), _t(12, 2));
    });

    test('with no server date it keeps its stamp', () {
      final device = _Device(_t(12, 0));
      final clock = device.clock();
      final stamped = clock.stamp(_a);
      expect(clock.confirm(_a, stamped: stamped), stamped);
      expect(clock.shown(_a, stamped), stamped);
    });

    test('a message stamped before midnight and stored after it takes the '
        'next day', () {
      final device = _Device(DateTime.utc(2026, 12, 1, 23, 59, 59, 900));
      final clock = device.clock();
      final stamped = clock.stamp(_a);
      final later = clock.stamp(_a);
      final stored = DateTime.utc(2026, 12, 2, 0, 0, 0, 400);
      final date = clock.confirm(_a, stamped: stamped, serverDate: stored);
      expect(date.day, 2);
      expect(clock.shown(_a, later).day, 2);
    });
  });
}
