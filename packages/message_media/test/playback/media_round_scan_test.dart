/// Holding a side of a playing round to run it back or forward.
///
/// **Seam:** `MediaRoundScanSession` over `FakeMediaItemPlayback` and a time
/// the test gives; and `MediaRoundScan`, the policy's values, as tables.
library;

import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/testing.dart';

const _id = MediaItemId('round');
const _length = Duration(seconds: 60);

Duration _ms(int ms) => Duration(milliseconds: ms);

void main() {
  late FakeMediaItemPlayback playback;
  late MediaRoundScanSession session;

  setUp(() {
    playback = FakeMediaItemPlayback(length: _length);
    session = MediaRoundScanSession();
  });
  tearDown(() {
    session.dispose();
    playback.dispose();
  });

  void put(MediaPlaybackPhase phase, {int at = 20000}) => playback.put(
    _id,
    MediaPlaybackState.active(phase, position: _ms(at), duration: _length),
  );

  bool begin({
    required bool forward,
    MediaRoundScan scan = const MediaRoundScan(),
  }) => session.begin(
    _id,
    forward: forward,
    scan: scan,
    playback: playback,
    total: _length,
  );

  List<(String, Object?)> intents() => [
    for (final it in playback.intents) (it.name, it.value),
  ];

  group('V-30, P-28: how fast', () {
    const scan = MediaRoundScan();
    for (final (ms, rate, jump) in [
      (0, 4.0, 3.0),
      (1999, 4.0, 3.0),
      (2000, 7.0, 6.0),
      (3999, 7.0, 6.0),
      (4000, 13.0, 12.0),
      (60000, 13.0, 12.0),
    ]) {
      test('after $ms ms', () {
        final step = scan.stepAt(_ms(ms));
        expect((step.rate, step.jump), (rate, jump));
      });
    }

    for (final (x, side) in [
      (0.0, false),
      (88.0, false),
      (90.0, null),
      (178.0, null),
      (266.0, null),
      (268.0, true),
      (356.0, true),
    ]) {
      test('where: $x of 356', () {
        expect(scan.sideOf(x, width: 356), side);
      });
    }
  });

  test('V-30: forward runs the sound faster in steps, and lets go', () {
    put(MediaPlaybackPhase.playing);
    expect(begin(forward: true), isTrue);
    expect(session.state.value?.moved, Duration.zero);
    expect(intents(), [('scan', 4.0)]);
    session.advance(_ms(300));
    expect(session.state.value?.moved, _ms(900));
    session.advance(_ms(1700));
    session.advance(_ms(100));
    expect(intents(), [('scan', 4.0), ('scan', 7.0)]);
    expect(session.state.value?.moved, _ms(6600));
    session.end();
    expect(intents().last, ('scan', null));
    expect(session.state.value, isNull);
    // The speed the user chose is not touched.
    expect(playback.intents.where((it) => it.name == 'setSpeed'), isEmpty);
  });

  test('V-30: one paused at its start runs forward, one at its end back', () {
    for (final (at, forward) in [(0, true), (60000, false)]) {
      put(MediaPlaybackPhase.paused, at: at);
      expect(begin(forward: forward), isTrue);
      session
        ..advance(Duration.zero)
        ..advance(_ms(200));
      expect(session.state.value?.moved, _ms(600));
      session.end();
    }
  });

  test('V-30: back moves the position each 350 ms, and once more at the '
      'end', () {
    put(MediaPlaybackPhase.playing);
    begin(forward: false);
    expect(intents(), isEmpty);
    session.advance(_ms(200));
    expect(session.state.value?.moved, _ms(600));
    expect(session.state.value?.share, closeTo(19.4 / 60, 1e-9));
    expect(intents(), isEmpty);
    session.advance(_ms(150));
    expect(intents(), [('seek', 18950 / 60000)]);
    session.advance(_ms(100));
    session.end();
    expect(intents(), [('seek', 18950 / 60000), ('seek', 18650 / 60000)]);
  });

  test('V-30: a paused one is moved forward the same way', () {
    put(MediaPlaybackPhase.paused);
    begin(forward: true);
    session.advance(_ms(350));
    expect(intents(), [('seek', 21050 / 60000)]);
  });

  test('V-30: it stops by itself at the start and at the end', () {
    put(MediaPlaybackPhase.playing, at: 500);
    begin(forward: false);
    session.advance(_ms(200));
    expect(session.state.value, isNull);
    expect(intents(), [('seek', 0.0)]);
    playback.intents.clear();
    put(MediaPlaybackPhase.playing, at: 59000);
    begin(forward: true);
    playback.put(_id, const MediaPlaybackState.idle());
    expect(session.state.value, isNull);
    expect(intents(), [('scan', 4.0), ('scan', null)]);
  });

  test('an item no slot has is not scanned, and a second hold replaces '
      'none', () {
    expect(begin(forward: true), isFalse);
    put(MediaPlaybackPhase.playing);
    expect(begin(forward: true), isTrue);
    for (var burst = 0; burst < 5; burst++) {
      expect(begin(forward: false), isFalse);
    }
    session.end();
    session.end();
    expect(intents(), [('scan', 4.0), ('scan', null)]);
  });
}
