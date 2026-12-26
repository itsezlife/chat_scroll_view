/// A value read from others: when it hears them, and when it tells.
library;

import 'package:chat_ui/src/listeners/derived_value.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Source extends ValueNotifier<int> {
  _Source(super._value);

  bool get isHeard => hasListeners;
}

void main() {
  test('hears its sources only while it is heard, and tells a change once', () {
    final source = _Source(4);
    var left = 0;
    final half = DerivedValue(
      [source],
      () => source.value ~/ 2,
      onUnheard: () => left++,
    );
    expect((half.value, source.isHeard), (2, false));
    source.value = 6;
    expect(half.value, 3, reason: 'read anew while no one hears it');

    var told = 0;
    void listen() => told++;
    half.addListener(listen);
    source
      ..value = 7
      ..value = 8;
    expect((half.value, told), (4, 1));

    half.removeListener(listen);
    expect((source.isHeard, left), (false, 1));
    half.removeListener(listen);
    expect(left, 1);
  });

  test('follows the source of the moment, and lets the last one go', () {
    final turn = _Source(0);
    final players = [_Source(1), _Source(2)];
    final value = DerivedValue(
      [turn],
      () => turn.value < players.length ? players[turn.value].value : null,
      follows: () => players.elementAtOrNull(turn.value),
    );
    final told = <int?>[];
    value.addListener(() => told.add(value.value));
    players.first.value = 10;
    turn.value = 1;
    players.first.value = 11;
    players.last.value = 20;
    turn.value = 2;
    expect(told, [10, 2, 20, null]);
    expect(players.any((player) => player.isHeard), isFalse);
  });

  test('looks by itself while its value asks for it', () {
    fakeAsync((async) {
      final plays = _Source(1);
      var at = 0;
      final position = DerivedValue(
        [plays],
        () => (plays.value, at),
        tick: (value) =>
            value.$1 == 1 ? const Duration(milliseconds: 50) : null,
      );
      var told = 0;
      position.addListener(() => told++);
      at = 1;
      async.elapse(const Duration(milliseconds: 50));
      expect((position.value, told), ((1, 1), 1));
      plays.value = 0;
      at = 2;
      async.elapse(const Duration(seconds: 1));
      expect(told, 2);
      expect(async.periodicTimerCount, 0);

      plays.value = 1;
      position.dispose();
      expect((async.periodicTimerCount, plays.isHeard), (0, false));
    });
  });
}
