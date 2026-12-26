import 'package:chat_ui/src/player/player_bar_notice.dart';
import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/player_bar_speed.dart';
import 'package:chat_ui/src/player/player_bar_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart' show PlaybackOrder, PlaybackRepeat;

const _minute = Duration(minutes: 1);

/// One value on Android, iOS, the desktop and the web, in this order.
void _row(
  String name,
  Object? Function(PlayerBarPolicy policy) read,
  List<Object?> expected,
) => test(name, () {
  final presets = [
    SoundPlatform.android,
    SoundPlatform.ios,
    SoundPlatform.desktop,
    SoundPlatform.web,
  ].map(PlayerBarPolicy.of);
  expect([for (final preset in presets) read(preset)], expected);
});

void main() {
  _row(
    'P-61, M-24: the text',
    (p) => {p.voice.text, p.round.text, p.music.text}.single,
    const [
      PlayerBarTextRule$Android(),
      PlayerBarTextRule$Ios(),
      PlayerBarTextRule$Desktop(),
      PlayerBarTextRule$Web(),
    ],
  );
  _row(
    'P-62, V-26: a voice and a round have a speed at any length',
    (p) => (p.voice.speedFrom, p.round.speedFrom),
    List.filled(4, (Duration.zero, Duration.zero)),
  );
  _row('M-21: music has a speed from', (p) => p.music.speedFrom, [
    _minute * 10,
    _minute * 10,
    _minute * 20,
    Duration.zero,
  ]);
  _row(
    'P-62, M-24: previous and next',
    (p) => {p.voice.steps, p.round.steps, p.music.steps}.single,
    [
      PlayerBarSteps.none,
      PlayerBarSteps.swipe,
      PlayerBarSteps.buttonsWhenLeading,
      PlayerBarSteps.buttons,
    ],
  );
  _row(
    'M-14: orders beside the normal one, for music only',
    (p) {
      expect([...p.voice.orders, ...p.round.orders], isEmpty);
      return p.music.orders;
    },
    [
      isEmpty,
      isEmpty,
      [PlaybackOrder.reversed, PlaybackOrder.shuffled],
      isEmpty,
    ],
  );
  _row(
    'M-16: repeat, for music only',
    (p) {
      expect([...p.voice.repeats, ...p.round.repeats], isEmpty);
      return p.music.repeats;
    },
    [
      isEmpty,
      isEmpty,
      [PlaybackRepeat.off, PlaybackRepeat.one, PlaybackRepeat.all],
      [PlaybackRepeat.off, PlaybackRepeat.all, PlaybackRepeat.one],
    ],
  );
  _row(
    'P-62, M-24: volume',
    (p) => {p.voice.hasVolume, p.round.hasVolume, p.music.hasVolume}.single,
    [false, false, true, true],
  );
  test('P-62: no volume on the web with touch', () {
    final touch = PlayerBarPolicy.of(SoundPlatform.web, hasTouch: true);
    expect(touch.voice.hasVolume, isFalse);
    expect(touch.music.hasVolume, isFalse);
    expect(touch.music.steps, PlayerBarSteps.buttons, reason: 'the rest stays');
  });
  _row(
    'P-29, V-30: the line of a voice, a round, music',
    (p) => [p.voice.progress, p.round.progress, p.music.progress],
    const [
      [
        PlayerBarProgress.shown,
        PlayerBarProgress.shown,
        PlayerBarProgress.shown,
      ],
      [
        PlayerBarProgress.shown,
        PlayerBarProgress.none,
        PlayerBarProgress.shown,
      ],
      [PlayerBarProgress.none, PlayerBarProgress.none, PlayerBarProgress.seeks],
      [
        PlayerBarProgress.seeks,
        PlayerBarProgress.seeks,
        PlayerBarProgress.seeks,
      ],
    ],
  );
  test('P-29, V-30: seeking, where the line seeks', () {
    expect(
      PlayerBarPolicy.of(SoundPlatform.desktop).seek,
      const PlayerBarSeekRule(playsAfter: true),
    );
    expect(
      PlayerBarPolicy.of(SoundPlatform.web).seek,
      const PlayerBarSeekRule(
        isLive: true,
        endGap: Duration(milliseconds: 100),
      ),
    );
  });
  _row(
    'P-63: a voice and a round open the item',
    (p) => {p.voice.opens, p.round.opens}.single,
    List.filled(4, PlayerBarOpens.item),
  );
  _row(
    'M-24, M-27: music opens, here and of another account',
    (p) => (p.music.opens, p.music.opensElsewhere),
    const [
      (PlayerBarOpens.player, PlayerBarOpens.player),
      (PlayerBarOpens.player, PlayerBarOpens.player),
      (PlayerBarOpens.nothing, PlayerBarOpens.item),
      (PlayerBarOpens.item, PlayerBarOpens.item),
    ],
  );
  _row(
    'M-26: a pointer at rest opens the full player, for music',
    (p) => (p.voice.hoverOpens, p.music.hoverOpens),
    const [
      (null, null),
      (null, null),
      (null, Duration(milliseconds: 300)),
      (null, null),
    ],
  );
  _row('P-64: close', (p) => p.closes, const [
    PlayerBarCloses.shown,
    PlayerBarCloses.shown,
    PlayerBarCloses.shown,
    PlayerBarCloses.everything,
  ]);
  const closeAndOpen = {PlayerBarAction.close, PlayerBarAction.open};
  _row('P-64: the host is asked before', (p) => p.asks, [
    closeAndOpen,
    PlayerBarAction.values.toSet(),
    closeAndOpen,
    closeAndOpen,
  ]);
  _row('P-60: loading is said after', (p) => p.loadingAfter, const [
    null,
    Duration(milliseconds: 100),
    Duration.zero,
    null,
  ]);
  _row(
    'P-19, V-26: a press on the speed, from each step and between',
    (p) => [
      for (final speed in [0.5, 1.0, 1.2, 1.5, 2.0])
        p.speed.tap.next(speed, other: 1.7),
    ],
    const [
      [1.5, 1.5, 2, 2, 1],
      [1, 1.5, 1.5, 2, 1],
      [1, 1.7, 1, 1, 1],
      [null, null, null, null, null],
    ],
  );
  _row('P-20: the menu opens by', (p) => p.speed.menu, const [
    PlayerBarMenuGesture.hold,
    PlayerBarMenuGesture.hold,
    PlayerBarMenuGesture.hover,
    PlayerBarMenuGesture.none,
  ]);
  _row('P-18, V-26: the steps of the menu', (p) => p.speed.steps, const [
    [0.5, 1, 1.2, 1.5, 1.7, 2],
    [0.5, 1, 1.5, 2],
    [0.5, 1, 1.2, 1.5, 1.7, 2],
    [0.5, 1, 1.5, 2],
  ]);
  _row('P-18, V-26: the slider of the menu', (p) => p.speed.slider, const [
    PlayerBarSpeedSlider(0.2, 3),
    PlayerBarSpeedSlider(0.2, 2.5),
    PlayerBarSpeedSlider(
      0.5,
      2.5,
      sticksTo: [0.8, 1, 1.2, 1.5, 1.7, 2, 2.2],
      settlesAfter: Duration(seconds: 1),
    ),
    null,
  ]);
  _row('P-24: what a change of speed tells', (p) => p.speed.notices, const [
    PlayerBarSpeedNotices$Android(),
    PlayerBarSpeedNotices$Ios(),
    PlayerBarSpeedNotices$None(),
    PlayerBarSpeedNotices$None(),
  ]);
  _row('P-24: the hint to hold the speed button', (p) => p.speed.hint, const [
    PlayerBarHintRule(
      most: 3,
      chance: 0.2,
      quietFor: Duration(milliseconds: 300),
    ),
    PlayerBarHintRule(fromTap: 3),
    null,
    null,
  ]);
}
