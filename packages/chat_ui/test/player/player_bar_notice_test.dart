import 'package:chat_ui/src/player/player_bar_notice.dart';
import 'package:chat_ui/src/player/player_bar_speed.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter_test/flutter_test.dart';

const _normal = PlayerBarNotice.normalSpeed();
const _twice = PlayerBarNotice.doubleSpeed();
const _tap = PlayerBarSpeedCause.tap;
const _pick = PlayerBarSpeedCause.pick;
const _slider = PlayerBarSpeedCause.slider;

// The table's rows: the change, then what each platform tells.
const List<
  (
    String row,
    double from,
    double to,
    PlayerBarSpeedCause cause,
    PlayerBarNotice? android,
    PlayerBarNotice? ios,
  )
>
_rows = [
  ('to the same', 1.5, 1.52, _slider, null, null),
  ('up to 1', 0.5, 1, _tap, null, _normal),
  ('up to 1 by the slider', 0.7, 1, _slider, null, _normal),
  ('down to 1', 2, 1, _tap, _normal, _normal),
  (
    'tap 1 to 1.5',
    1,
    1.5,
    _tap,
    PlayerBarNotice.speed(1.5),
    PlayerBarNotice.speed(1.5),
  ),
  ('tap 1.5 to 2', 1.5, 2, _tap, _twice, _twice),
  (
    'tap to 2 from another',
    1.7,
    2,
    _tap,
    PlayerBarNotice.speed(2),
    PlayerBarNotice.speed(2),
  ),
  ('picked 2 from 1', 1, 2, _pick, PlayerBarNotice.speed(2), _twice),
  ('picked 2 from 1.5', 1.5, 2, _pick, PlayerBarNotice.speed(2), _twice),
  (
    'picked 2 from another',
    1.2,
    2,
    _pick,
    PlayerBarNotice.speed(2),
    PlayerBarNotice.speed(2),
  ),
  ('picked 0.5 from 1', 1, 0.5, _pick, PlayerBarNotice.speed(0.5), null),
  (
    'picked 0.5 from another',
    1.2,
    0.5,
    _pick,
    PlayerBarNotice.speed(0.5),
    PlayerBarNotice.speed(0.5),
  ),
  (
    'slid to 2.3',
    1,
    2.3,
    _slider,
    PlayerBarNotice.speed(2.3),
    PlayerBarNotice.speed(2.3),
  ),
];

void main() {
  for (final (row, from, to, cause, android, ios) in _rows) {
    test('P-24: $row', () {
      expect(
        const PlayerBarSpeedNotices$Android().of(from, to, cause),
        android,
        reason: 'Android',
      );
      expect(
        const PlayerBarSpeedNotices$Ios().of(from, to, cause),
        ios,
        reason: 'iOS',
      );
      expect(const PlayerBarSpeedNotices$None().of(from, to, cause), isNull);
    });
  }

  test('P-18: a speed is written without an empty decimal', () {
    expect([1.5, 2.0, 0.5].map(PlayerBarSpeed.format), ['1.5', '2', '0.5']);
  });

  test('P-24: the words of each notice', () {
    final strings = ChromeStringsPresets.english.player!;
    expect(
      const [
        _normal,
        _twice,
        PlayerBarNotice.speed(1.5),
        PlayerBarNotice.speed(3),
        PlayerBarNotice.holdForSpeeds(),
      ].map((notice) => notice.say(strings)),
      [
        'Audio will play at normal speed.',
        'Audio will play two times faster.',
        'Audio will play at 1.5x speed.',
        'Audio will play at 3x speed.',
        'Long tap for more speed values.',
      ],
    );
  });
}
