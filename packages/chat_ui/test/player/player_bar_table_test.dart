import 'dart:async';

import 'package:chat_ui/src/player/player_bar_controller.dart';
import 'package:chat_ui/src/player/player_bar_facts.dart';
import 'package:chat_ui/src/player/player_bar_notice.dart';
import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/player_bar_speed.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/player_bar_text.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundKind;
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

import 'player_bar_rig.dart';

final _voice = PlayerBarRig.voice('Anna');
final _song = PlayerBarRig.music('song');

void main() {
  test('B-01: an item in a slot shows the bar', () {
    final rig = PlayerBarRig();
    expect(rig.bar.value, isA<PlayerBarState$Hidden>());
    rig.player.play(_voice);
    expect(rig.shown.item, _voice);
    expect(rig.shown.slot, PlaybackSlotKind.voice);
    expect(rig.shown.phase, PlayerBarPhase.playing);
    expect(rig.told, hasLength(1));
  });

  test('B-01: made while something plays, the bar starts shown', () {
    final player = FakeSharedPlayer()..play(_voice);
    final rig = PlayerBarRig(player: player);
    expect(rig.bar.value, isA<PlayerBarState$Shown>());
    expect(rig.told, isEmpty);
  });

  test('B-01: the phase follows the slot', () {
    final rig = PlayerBarRig()..bar;
    rig.player.play(_voice);
    rig.player.voice.pause();
    expect(rig.shown.phase, PlayerBarPhase.paused);
    rig.player.voice.play();
    expect(rig.shown.phase, PlayerBarPhase.playing);
    rig.player.voice.show(
      PlaybackSlotState$Failed(_voice, PlaybackProblem.missing),
    );
    expect(rig.shown.phase, PlayerBarPhase.failed);
    expect(rig.shown.problem, PlaybackProblem.missing);
  });

  test('B-02, B-03: the voice shows over the music, which comes back', () {
    final rig = PlayerBarRig()..bar;
    rig.player.play(_song);
    rig.player.play(_voice);
    expect(rig.shown.item, _voice);
    rig.told.clear();
    rig.player.voice.close();
    expect(rig.shown.item, _song);
    expect(rig.shown.slot, PlaybackSlotKind.music);
    expect(rig.told, hasLength(1), reason: 'the bar does not blink');
    rig.player.music.close();
    expect(rig.isHidden, isTrue);
  });

  test('a moved position tells nothing', () {
    final rig = PlayerBarRig()..bar;
    rig.player.play(_voice);
    rig.told.clear();
    rig.player.voice.seekTo(const Duration(seconds: 3));
    expect(rig.told, isEmpty);
    expect(rig.bar.position, const Duration(seconds: 3));
  });

  test('B-04: the filter hides an item, not what is under it', () {
    final rig = PlayerBarRig(filter: (item) => item != _voice)..bar;
    rig.player.play(_song);
    expect(rig.shown.item, _song);
    rig.player.play(_voice);
    expect(rig.isHidden, isTrue);
    rig.bar.filter = null;
    expect(rig.shown.item, _voice);
  });

  test('B-05: a screen suppresses the bar for a while', () {
    final rig = PlayerBarRig()..bar;
    rig.player.play(_voice);
    rig.bar.isSuppressed = true;
    expect(rig.isHidden, isTrue);
    rig.player.play(_song);
    expect(rig.isHidden, isTrue);
    rig.bar.isSuppressed = false;
    expect(rig.shown.item, _voice);
  });

  test('B-23: the text follows what is known of the item', () {
    final rig = PlayerBarRig()..bar;
    rig.player.play(_voice);
    final line = rig.shown.text.lines.first;
    expect(line.words.first, const PlayerBarWord.name('Anna', isStrong: true));
    rig.facts[_voice.key]!.value = const PlayerBarFacts(sender: 'Boris');
    expect(
      rig.shown.text.lines.first.words.first,
      const PlayerBarWord.name('Boris', isStrong: true),
    );
    rig.player.play(_song);
    rig.player.voice.close();
    expect(rig.facts[_voice.key]!.isListened, isFalse);
  });

  group('the controls:', () {
    PlayerBarState$Shown show(PlayerBarPolicy policy, PlaybackItem item) =>
        (PlayerBarRig(policy: policy)
              ..bar
              ..player.play(item))
            .shown;

    test('M-21: music has a speed from its length on', () {
      bool hasSpeed(Duration? length) => show(
        PlayerBarPolicy.android,
        PlayerBarRig.music('a', length: length),
      ).controls.contains(PlayerBarControl.speed);
      expect(hasSpeed(const Duration(minutes: 10)), isTrue);
      expect(hasSpeed(const Duration(minutes: 9, seconds: 59)), isFalse);
      expect(hasSpeed(null), isFalse, reason: 'not known');
      final browser = show(
        PlayerBarPolicy.web,
        PlayerBarRig.music('a', length: null),
      );
      expect(browser.controls, contains(PlayerBarControl.speed));
      expect(
        show(PlayerBarPolicy.android, _voice).controls,
        contains(PlayerBarControl.speed),
      );
    });

    test('P-62: what each platform has for a song', () {
      Set<PlayerBarControl> of(PlayerBarPolicy policy) =>
          show(policy, _song).controls;
      expect(of(PlayerBarPolicy.android), isEmpty);
      expect(of(PlayerBarPolicy.ios), isEmpty);
      expect(of(PlayerBarPolicy.desktop), {
        PlayerBarControl.order,
        PlayerBarControl.repeat,
        PlayerBarControl.volume,
      });
      expect(
        of(PlayerBarPolicy.web),
        PlayerBarControl.values.toSet()..remove(PlayerBarControl.order),
      );
      expect(show(PlayerBarPolicy.ios, _song).canSwipe, isTrue);
      expect(show(PlayerBarPolicy.web, _song).canSwipe, isFalse);
    });

    test('P-62: previous and next, while one of them leads somewhere', () {
      final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
      final other = PlayerBarRig.music('other');
      rig.player.play(_song, queue: PlaybackList([_song, other]));
      expect(
        rig.shown.controls,
        containsAll([PlayerBarControl.previous, PlayerBarControl.next]),
      );
      expect(rig.shown.hasPrevious, isFalse);
      expect(rig.shown.hasNext, isTrue);
    });

    test('P-29: the line goes by the kind', () {
      expect(
        show(PlayerBarPolicy.ios, PlayerBarRig.round('r')).progress,
        PlayerBarProgress.none,
      );
      expect(
        show(PlayerBarPolicy.desktop, _song).progress,
        PlayerBarProgress.seeks,
      );
      expect(
        show(PlayerBarPolicy.desktop, _song).duration,
        const Duration(minutes: 3),
      );
    });

    test('M-24, M-27: where the text goes, by the account', () {
      final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
      rig.player.play(_song);
      expect(rig.shown.opens, PlayerBarOpens.nothing);
      rig.facts[_song.key]!.value = const PlayerBarFacts(isElsewhere: true);
      expect(rig.shown.opens, PlayerBarOpens.item);
    });

    test('the speed and what repeats are the slot\'s', () {
      final rig = PlayerBarRig(policy: PlayerBarPolicy.web)..bar;
      rig.player.play(_song);
      rig.player.music
        ..setSpeed(1.5)
        ..setRepeat(PlaybackRepeat.one);
      expect(rig.shown.speed, 1.5);
      expect(rig.shown.menuSpeed, 1.5);
      expect(rig.shown.repeat, PlaybackRepeat.one);
    });

    test('another policy, as the window changes', () {
      final rig = PlayerBarRig(policy: PlayerBarPolicy.web)..bar;
      rig.player.play(_voice);
      expect(rig.shown.controls, contains(PlayerBarControl.volume));
      rig.bar.policy = PlayerBarPolicy.webTouch;
      expect(rig.shown.controls, isNot(contains(PlayerBarControl.volume)));
    });
  });

  group('loading:', () {
    PlaybackSlotState loading(PlaybackItem item) =>
        PlaybackSlotState$Loading(item);

    test('B-06: is said after its wait, or at once, or never', () {
      fakeAsync((time) {
        final ios = PlayerBarRig(policy: PlayerBarPolicy.ios)..bar;
        final android = PlayerBarRig()..bar;
        final desktop = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
        for (final rig in [ios, android, desktop]) {
          rig.player.voice.show(loading(_voice));
        }
        expect(desktop.shown.phase, PlayerBarPhase.loading);
        expect(ios.shown.phase, PlayerBarPhase.playing);
        time.elapse(const Duration(milliseconds: 99));
        expect(ios.shown.phase, PlayerBarPhase.playing);
        time.elapse(const Duration(milliseconds: 1));
        expect(ios.shown.phase, PlayerBarPhase.loading);
        time.elapse(const Duration(minutes: 1));
        expect(android.shown.phase, PlayerBarPhase.playing);
      });
    });

    test('B-07: a short one is never said', () {
      fakeAsync((time) {
        final rig = PlayerBarRig(policy: PlayerBarPolicy.ios)..bar;
        rig.player.voice.show(loading(_voice));
        time.elapse(const Duration(milliseconds: 90));
        rig.player.voice.show(PlaybackSlotState$Playing(_voice));
        time.elapse(const Duration(seconds: 1));
        expect(rig.told, hasLength(1));
      });
    });

    test('B-08: another item starts the wait over', () {
      fakeAsync((time) {
        final rig = PlayerBarRig(policy: PlayerBarPolicy.ios)..bar;
        rig.player.voice.show(loading(_voice));
        time.elapse(const Duration(milliseconds: 90));
        rig.player.voice.show(loading(PlayerBarRig.voice('Boris')));
        time.elapse(const Duration(milliseconds: 90));
        expect(rig.shown.phase, PlayerBarPhase.playing);
        time.elapse(const Duration(milliseconds: 10));
        expect(rig.shown.phase, PlayerBarPhase.loading);
      });
    });
  });

  group('the intents:', () {
    test('B-09: the toggle pauses, plays, and tries a failed item again', () {
      final rig = PlayerBarRig()..bar;
      rig.bar.toggle();
      expect(rig.isHidden, isTrue);
      rig.player.play(_voice);
      rig.bar.toggle();
      expect(rig.shown.phase, PlayerBarPhase.paused);
      rig.bar.toggle();
      expect(rig.shown.phase, PlayerBarPhase.playing);
      rig.player.voice.show(PlaybackSlotState$Loading(_voice));
      rig.bar.toggle();
      expect(rig.shown.phase, PlayerBarPhase.paused);
      rig.player.voice.show(
        PlaybackSlotState$Failed(_voice, PlaybackProblem.missing),
      );
      rig.bar.toggle();
      expect(rig.shown.phase, PlayerBarPhase.playing);
    });

    test('B-10: next and previous go where there is a neighbour', () {
      final other = PlayerBarRig.music('other');
      final rig = PlayerBarRig(policy: PlayerBarPolicy.web)..bar;
      rig.player.play(_song, queue: PlaybackList([_song, other]));
      rig.bar.previous();
      expect(rig.shown.item, _song);
      rig.bar.next();
      expect(rig.shown.item, other);
      rig.bar.next();
      expect(rig.shown.item, other);
      rig.bar.previous();
      expect(rig.shown.item, _song);
    });

    test('B-10: not where the platform has no way to its neighbours', () {
      final rig = PlayerBarRig()..bar;
      rig.player.play(
        _song,
        queue: PlaybackList([_song, PlayerBarRig.music('other')]),
      );
      rig.bar.next();
      expect(rig.shown.item, _song);
    });

    test('B-11, P-64: close ends the slot it shows, the other comes back', () {
      final rig = PlayerBarRig()..bar;
      rig.player
        ..play(_song)
        ..play(_voice);
      rig.bar.close();
      expect(rig.shown.item, _song);
      rig.bar.close();
      expect(rig.isHidden, isTrue);
    });

    test('B-11, P-64: or everything', () {
      final rig = PlayerBarRig(policy: PlayerBarPolicy.web)..bar;
      rig.player
        ..play(_song)
        ..play(_voice);
      rig.told.clear();
      rig.bar.close();
      expect(rig.isHidden, isTrue);
      expect(rig.player.music.state.value, isA<PlaybackSlotState$Empty>());
      expect(rig.told, hasLength(1), reason: 'the music does not show up');
    });

    test('B-20: repeat goes through its modes, where there is a button', () {
      final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
      rig.player.play(_song);
      final seen = <PlaybackRepeat>[];
      for (var i = 0; i < 3; i++) {
        rig.bar.cycleRepeat();
        seen.add(rig.shown.repeat);
      }
      expect(seen, [
        PlaybackRepeat.one,
        PlaybackRepeat.all,
        PlaybackRepeat.off,
      ]);
      rig.player.play(_voice);
      rig.bar.cycleRepeat();
      expect(rig.player.voice.state.value.repeat, PlaybackRepeat.off);
    });

    test('B-26: no order without its button, nor one it does not offer', () {
      final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
      rig.player.play(_voice);
      rig.bar.chooseOrder(PlaybackOrder.reversed);
      expect(rig.player.voice.state.value.order, PlaybackOrder.normal);
      rig.bar.policy = PlayerBarPolicy.desktop.copyWith(
        music: PlayerBarPolicy.desktop.music.copyWith(
          orders: [PlaybackOrder.shuffled],
        ),
      );
      rig.player.play(_song);
      rig.bar.chooseOrder(PlaybackOrder.reversed);
      expect(rig.shown.order, PlaybackOrder.normal);
    });

    test('B-26: an order is set, and the same one again is the normal one', () {
      final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
      rig.player.play(_song);
      expect(rig.shown.order, PlaybackOrder.normal);
      final seen = <PlaybackOrder>[];
      for (final order in [
        PlaybackOrder.reversed,
        PlaybackOrder.shuffled,
        PlaybackOrder.shuffled,
      ]) {
        rig.bar.chooseOrder(order);
        seen.add(rig.shown.order);
      }
      expect(seen, [
        PlaybackOrder.reversed,
        PlaybackOrder.shuffled,
        PlaybackOrder.normal,
      ]);
    });
  });

  group('open:', () {
    test('B-12, P-63, M-24: goes to the item or to the full player', () {
      final rig = PlayerBarRig()..bar;
      rig.bar.open();
      rig.player.play(_song);
      rig.bar.open();
      rig.player.play(_voice);
      rig.bar.open();
      expect(rig.opened, [
        PlayerBarDestination.player(_song),
        PlayerBarDestination.item(_voice),
      ]);
    });

    test('B-12, M-27: goes nowhere where the text leads nowhere', () {
      final asked = <PlayerBarAction>[];
      final rig = PlayerBarRig(
        policy: PlayerBarPolicy.desktop,
        mayAct: (action, item) {
          asked.add(action);
          return true;
        },
      )..bar;
      rig.player.play(_song);
      rig.bar.open();
      expect(rig.opened, isEmpty);
      expect(asked, isEmpty);
    });
  });

  group('the host is asked:', () {
    test('B-13: a refused close or jump does not happen', () {
      final asked = <(PlayerBarAction, PlaybackItem)>[];
      final rig = PlayerBarRig(
        mayAct: (action, item) {
          asked.add((action, item));
          return false;
        },
      )..bar;
      rig.player.play(_voice);
      rig.bar
        ..close()
        ..open();
      expect(rig.shown.item, _voice);
      expect(rig.opened, isEmpty);
      expect(asked, [
        (PlayerBarAction.close, _voice),
        (PlayerBarAction.open, _voice),
      ]);
      rig.bar.toggle();
      expect(asked, hasLength(2), reason: 'the toggle is not asked for');
      expect(rig.shown.phase, PlayerBarPhase.paused);
    });

    test('B-13, P-64: iOS asks before the toggle and the steps too', () {
      final asked = <PlayerBarAction>[];
      final rig = PlayerBarRig(
        policy: PlayerBarPolicy.ios,
        mayAct: (action, item) {
          asked.add(action);
          return false;
        },
      )..bar;
      final other = PlayerBarRig.music('other');
      rig.player.play(
        _song,
        queue: PlaybackList([PlayerBarRig.music('first'), _song, other]),
      );
      rig.bar
        ..toggle()
        ..next()
        ..previous();
      expect(asked, [
        PlayerBarAction.toggle,
        PlayerBarAction.next,
        PlayerBarAction.previous,
      ]);
      expect(rig.shown.item, _song);
      expect(rig.shown.phase, PlayerBarPhase.playing);
    });

    test('B-14: a burst of presses asks one question', () async {
      final answer = Completer<bool>();
      var questions = 0;
      final rig = PlayerBarRig(
        mayAct: (action, item) {
          questions++;
          return answer.future;
        },
      )..bar;
      rig.player.play(_voice);
      rig.bar
        ..open()
        ..open()
        ..close()
        ..open();
      expect(questions, 1);
      expect(rig.opened, isEmpty);
      answer.complete(true);
      await pumpEventQueue();
      expect(rig.opened, [PlayerBarDestination.item(_voice)]);
      expect(rig.shown.item, _voice);
      rig.bar.open();
      expect(questions, 2, reason: 'the question is over');
    });

    test('B-15: an answer that comes after the item went', () async {
      final other = PlayerBarRig.voice('Boris');
      Future<PlayerBarRig> after(
        PlayerBarPolicy policy,
        void Function(PlayerBarController bar) press,
      ) async {
        final answer = Completer<bool>();
        final rig = PlayerBarRig(
          policy: policy,
          mayAct: (action, item) => answer.future,
        )..bar;
        rig.player.play(_voice);
        press(rig.bar);
        rig.player.play(other);
        answer.complete(true);
        await pumpEventQueue();
        return rig;
      }

      final opened = await after(PlayerBarPolicy.ios, (bar) => bar.open());
      expect(opened.opened, [PlayerBarDestination.item(_voice)]);
      final closed = await after(PlayerBarPolicy.ios, (bar) => bar.close());
      expect(closed.isHidden, isTrue);
      final toggled = await after(PlayerBarPolicy.ios, (bar) => bar.toggle());
      expect(toggled.shown.phase, PlayerBarPhase.playing);
    });

    test('B-14: a question that fails is over, and answered no', () async {
      final errors = <Object>[];
      late PlayerBarRig rig;
      var fails = true;
      await runZonedGuarded(() async {
        rig = PlayerBarRig(
          mayAct: (action, item) async => fails ? throw StateError('') : true,
        )..bar;
        rig.player.play(_voice);
        rig.bar.close();
        await pumpEventQueue();
      }, (error, _) => errors.add(error));
      expect(errors, hasLength(1), reason: 'the host hears of its error');
      expect(rig.shown.item, _voice);
      fails = false;
      rig.bar.close();
      await pumpEventQueue();
      expect(rig.isHidden, isTrue);
    });
  });

  group('the speed button:', () {
    test('B-16, P-24: a press sets the next speed and tells it', () {
      final rig = PlayerBarRig()..bar;
      rig.bar.tapSpeed();
      expect(rig.notices, isEmpty);
      rig.player.play(_voice);
      final seen = <double>[];
      for (var i = 0; i < 3; i++) {
        rig.bar.tapSpeed();
        seen.add(rig.shown.speed);
      }
      expect(seen, [1.5, 2, 1]);
      expect(rig.notices.where((it) => it is! PlayerBarNotice$HoldForSpeeds), [
        const PlayerBarNotice.speed(1.5),
        const PlayerBarNotice.doubleSpeed(),
        const PlayerBarNotice.normalSpeed(),
      ]);
    });

    test('B-16: nothing for an item without the button', () {
      final rig = PlayerBarRig()..bar;
      rig.player.play(_song);
      rig.bar
        ..tapSpeed()
        ..holdSpeed()
        ..pickSpeed(2);
      expect(rig.shown.speed, 1);
      expect(rig.menus, 0);
      expect(rig.notices, isEmpty);
    });

    test('B-16, P-20: the gesture that opens the menu', () {
      List<int> menusOf(PlayerBarPolicy policy) => [
        for (final press in <void Function(PlayerBarController)>[
          (bar) => bar.tapSpeed(),
          (bar) => bar.holdSpeed(),
          (bar) => bar.hoverSpeed(),
        ])
          () {
            final rig = PlayerBarRig(policy: policy)..bar;
            rig.player.play(_voice);
            press(rig.bar);
            return rig.menus;
          }(),
      ];
      expect(menusOf(PlayerBarPolicy.android), [0, 1, 0]);
      expect(menusOf(PlayerBarPolicy.ios), [0, 1, 0]);
      expect(menusOf(PlayerBarPolicy.desktop), [0, 0, 1]);
      expect(menusOf(PlayerBarPolicy.web), [1, 0, 0]);
    });

    test('B-16, P-19, R-06: a desktop press goes back to the last other speed '
        'the player keeps, one of an earlier run too', () {
      final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop);
      rig.player.voice
        ..setSpeed(1.2)
        ..setSpeed(1);
      rig.player.play(_voice);
      rig.bar.tapSpeed();
      expect(rig.shown.speed, 1.2);
      rig.bar.pickSpeed(2);
      rig.bar.tapSpeed();
      expect(rig.shown.speed, 1);
      rig.bar.tapSpeed();
      expect(rig.shown.speed, 2);
      expect(rig.notices, isEmpty);
    });

    test('B-17, B-33: a picked speed is set to one decimal and told', () {
      final rig = PlayerBarRig()..bar;
      rig.player.play(_voice);
      rig.bar.pickSpeed(1.2000001);
      expect(rig.shown.speed, 1.2);
      expect(rig.notices, [const PlayerBarNotice.speed(1.2)]);
      rig.bar.pickSpeed(1.2);
      expect(rig.notices, hasLength(1));
    });
  });

  group('the slider of the speed menu:', () {
    test('B-18: sets the speed as it moves', () {
      final rig = PlayerBarRig()..bar;
      rig.player.play(_voice);
      rig.bar.slideSpeed(1.234);
      expect(rig.shown.speed, 1.2);
      rig.bar.slideSpeed(9);
      expect(rig.shown.speed, 3);
      expect(rig.notices, isEmpty);
    });

    test('B-18: or shows it, and sets it at rest', () {
      fakeAsync((time) {
        final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
        rig.player.play(_voice);
        rig.bar.slideSpeed(1.3);
        time.elapse(const Duration(milliseconds: 900));
        rig.bar.slideSpeed(1.4);
        expect(rig.shown.speed, 1);
        expect(rig.shown.menuSpeed, 1.4);
        time.elapse(const Duration(milliseconds: 999));
        expect(rig.shown.speed, 1);
        time.elapse(const Duration(milliseconds: 1));
        expect(rig.shown.speed, 1.4);
      });
    });

    test('B-18: or on release', () {
      fakeAsync((time) {
        final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
        rig.player.play(_voice);
        rig.bar
          ..slideSpeed(2.18)
          ..endSpeedSlide();
        expect(rig.shown.speed, 2.2);
        rig.bar.pickSpeed(1);
        time.elapse(const Duration(seconds: 2));
        expect(rig.shown.speed, 1, reason: 'nothing waits any more');
      });
    });

    test('B-19: the menu closes with one notice of the whole way', () {
      final rig = PlayerBarRig()..bar;
      rig.player.play(_voice);
      rig.bar.closeSpeedMenu();
      expect(rig.notices, isEmpty);
      rig.bar
        ..slideSpeed(1.4)
        ..slideSpeed(2.3)
        ..closeSpeedMenu();
      expect(rig.notices, [const PlayerBarNotice.speed(2.3)]);
      rig.bar
        ..slideSpeed(1)
        ..slideSpeed(2.3)
        ..closeSpeedMenu();
      expect(rig.notices, hasLength(1), reason: 'back where it was');
    });

    test('B-18: a speed that waits goes with its item', () {
      fakeAsync((time) {
        final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
        rig.player.play(_voice);
        rig.bar.slideSpeed(2);
        rig.player.play(PlayerBarRig.voice('Boris'));
        expect(rig.shown.menuSpeed, 1);
        time.elapse(const Duration(seconds: 2));
        expect(rig.shown.speed, 1);
      });
    });
  });

  group('the hint to hold the speed button:', () {
    test('P-24: what the host read after the bar was made counts', () {
      final rig = PlayerBarRig()..bar;
      rig.hint = const PlayerBarHintRecord(taps: 9, shown: 3);
      rig.player.play(_voice);
      rig.bar.tapSpeed();
      expect(
        rig.notices,
        isNot(contains(const PlayerBarNotice.holdForSpeeds())),
      );
    });

    const quiet = Duration(milliseconds: 301);
    int hints(PlayerBarRig rig) =>
        rig.notices.whereType<PlayerBarNotice$HoldForSpeeds>().length;

    test('P-24: after a press that is not in a burst, by its chance', () {
      final rig = PlayerBarRig()..bar;
      rig.player.play(_voice);
      rig.chance = 0.2;
      rig.bar.tapSpeed();
      expect(hints(rig), 0, reason: 'the dice');
      rig.chance = 0.19;
      rig.now += const Duration(milliseconds: 300);
      rig.bar.tapSpeed();
      expect(hints(rig), 0, reason: 'a burst');
      rig.now += quiet;
      rig.bar.tapSpeed();
      expect(hints(rig), 1);
      expect(rig.hint.shown, 1);
      rig.now += quiet;
      rig.bar.tapSpeed();
      expect(hints(rig), 1, reason: 'once per bar');
    });

    test('P-24: three times in all', () {
      final rig = PlayerBarRig()
        ..hint = const PlayerBarHintRecord(taps: 9, shown: 3)
        ..bar;
      rig.player.play(_voice);
      rig.bar.tapSpeed();
      expect(hints(rig), 0);
    });

    test('P-24: on iOS after the third press ever, once', () {
      final rig = PlayerBarRig(policy: PlayerBarPolicy.ios)
        ..hint = const PlayerBarHintRecord(taps: 1)
        ..bar;
      rig.player.play(_voice);
      rig.bar.tapSpeed();
      expect(hints(rig), 0);
      rig.bar.tapSpeed();
      expect(hints(rig), 1);
      expect(rig.hint, const PlayerBarHintRecord(taps: 3, shown: 1));
      rig.bar.tapSpeed();
      expect(hints(rig), 1);
    });

    test('P-24: none on a desktop', () {
      final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
      rig.player.play(_voice);
      rig.bar.tapSpeed();
      expect(hints(rig), 0);
    });
  });

  group('the line:', () {
    const at = Duration(seconds: 42);

    test('B-21, P-29: silent while held, moved on release, then plays', () {
      final slot = _HeldSlot();
      final rig = PlayerBarRig(
        policy: PlayerBarPolicy.desktop,
        player: _HeldPlayer(slot),
      )..bar;
      slot.state.value = PlaybackSlotState$Paused(
        _song,
        duration: _song.duration,
      );
      rig.bar
        ..beginSeek()
        ..seekTo(at);
      expect(rig.shown.seekPosition, at);
      expect(rig.bar.position, at);
      expect(slot.log, ['hold, silent']);
      rig.bar.endSeek();
      expect(slot.log, ['hold, silent', 'seek $at', 'release, plays']);
      expect(rig.shown.seekPosition, isNull);
    });

    test('B-21, P-29: or moved at once, never to the very end', () {
      final slot = _HeldSlot();
      final rig = PlayerBarRig(
        policy: PlayerBarPolicy.web,
        player: _HeldPlayer(slot),
      )..bar;
      slot.state.value = PlaybackSlotState$Playing(
        _song,
        duration: _song.duration,
      );
      const last = Duration(minutes: 2, seconds: 59, milliseconds: 900);
      rig.bar
        ..beginSeek()
        ..seekTo(at)
        ..seekTo(const Duration(minutes: 5))
        ..endSeek();
      expect(slot.log, ['hold, silent', 'seek $at', 'seek $last', 'release']);
    });

    test('B-21: a seek given up leaves the item where it was', () {
      final slot = _HeldSlot();
      final rig = PlayerBarRig(
        policy: PlayerBarPolicy.desktop,
        player: _HeldPlayer(slot),
      )..bar;
      slot.state.value = PlaybackSlotState$Playing(
        _song,
        duration: _song.duration,
      );
      rig.bar
        ..beginSeek()
        ..seekTo(at)
        ..cancelSeek();
      expect(slot.log, ['hold, silent', 'release']);
      expect(rig.shown.seekPosition, isNull);
    });

    test('B-21: nothing where the line does not seek', () {
      final slot = _HeldSlot();
      final rig = PlayerBarRig(player: _HeldPlayer(slot))..bar;
      slot.state.value = PlaybackSlotState$Playing(
        _song,
        duration: _song.duration,
      );
      rig.bar
        ..beginSeek()
        ..seekTo(at)
        ..endSeek();
      expect(slot.log, isEmpty);
    });

    test('B-22: another item drops the seek', () {
      final slot = _HeldSlot();
      final rig = PlayerBarRig(
        policy: PlayerBarPolicy.desktop,
        player: _HeldPlayer(slot),
      )..bar;
      slot.state.value = PlaybackSlotState$Playing(
        _song,
        duration: _song.duration,
      );
      rig.bar
        ..beginSeek()
        ..seekTo(at);
      slot.state.value = PlaybackSlotState$Playing(PlayerBarRig.music('other'));
      expect(rig.shown.seekPosition, isNull);
      rig.bar
        ..seekTo(at)
        ..endSeek();
      expect(slot.log, ['hold, silent', 'release']);
    });
  });

  test('B-22: the text of the next item is not told with the old names', () {
    final rig = PlayerBarRig(policy: PlayerBarPolicy.web)..bar;
    final other = PlayerBarRig.voice('Boris');
    rig.player.play(_voice);
    rig.bar
      ..beginSeek()
      ..seekTo(const Duration(seconds: 2));
    rig.told.clear();
    rig.player.play(other);
    for (final state in rig.told.cast<PlayerBarState$Shown>()) {
      expect(state.item, other);
      expect(
        state.text.lines.first.words.first,
        const PlayerBarWord.name('Boris'),
      );
    }
    expect(rig.told, hasLength(1));
  });

  test(' a host with another design swaps rules, not the controller', () {
    final rig = PlayerBarRig(
      policy: PlayerBarPolicy.android.copyWith(
        voice: const PlayerBarKindRule(
          text: _OneWord(),
          steps: PlayerBarSteps.buttons,
          opens: PlayerBarOpens.player,
        ),
        speed: PlayerBarPolicy.android.speed.copyWith(
          tap: const _Slower(),
          notices: const PlayerBarSpeedNotices$None(),
          hint: () => null,
        ),
        closes: PlayerBarCloses.everything,
        loadingAfter: () => Duration.zero,
      ),
    )..bar;
    rig.player
      ..play(_song)
      ..play(_voice);
    expect(rig.shown.text.lines.single.words, [
      const PlayerBarWord.kind(SoundKind.voiceMessage),
    ]);
    expect(rig.shown.controls, contains(PlayerBarControl.next));
    rig.bar
      ..tapSpeed()
      ..open();
    expect(rig.shown.speed, 0.9);
    expect(rig.notices, isEmpty);
    expect(rig.opened, [PlayerBarDestination.player(_voice)]);
    rig.player.voice.show(PlaybackSlotState$Loading(_voice));
    expect(rig.shown.phase, PlayerBarPhase.loading);
    rig.bar.close();
    expect(rig.isHidden, isTrue);
  });

  group('a pointer on the text:', () {
    test('B-24, M-26: asks for the full player once it rests', () {
      fakeAsync((time) {
        final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
        rig.player.play(_song);
        rig.bar.hoverText(isOver: true);
        time.elapse(const Duration(milliseconds: 299));
        rig.bar.hoverText(isOver: false);
        time.elapse(const Duration(seconds: 1));
        expect(rig.opened, isEmpty);
        rig.bar.hoverText(isOver: true);
        time.elapse(const Duration(milliseconds: 300));
        expect(rig.opened, [PlayerBarDestination.player(_song)]);
      });
    });

    test('B-24: not over a voice message', () {
      fakeAsync((time) {
        final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
        rig.player.play(_voice);
        rig.bar.hoverText(isOver: true);
        time.elapse(const Duration(seconds: 1));
        expect(rig.opened, isEmpty);
      });
    });
  });

  test('P-62: the volume is the app\'s own, where the bar has it', () {
    final player = FakeSharedPlayer(
      policy: const SharedPlayerPolicy(
        volume: PlaybackVolumeRule(
          isOwn: true,
          loudest: {SoundKind.voiceMessage: 2},
        ),
      ),
    );
    final rig = PlayerBarRig(policy: PlayerBarPolicy.web, player: player)..bar;
    rig.player.play(_song);
    expect(rig.bar.loudest, 1);
    rig.player.play(_voice);
    expect(rig.bar.loudest, 2);
    rig.bar.setVolume(0.4);
    expect(rig.bar.volume.value.level, 0.4);
    rig.bar.setMuted(isMuted: true);
    expect(rig.bar.volume.value.isMuted, isTrue);
    rig.bar.policy = PlayerBarPolicy.webTouch;
    rig.bar.setVolume(1);
    expect(rig.bar.volume.value.level, 0.4);
  });

  group('listeners:', () {
    test('one added twice hears once, and none once it is taken off', () {
      final rig = PlayerBarRig()..bar;
      var states = 0;
      final opened = <PlayerBarDestination>[];
      void onState() => states++;
      void onOpen(PlayerBarDestination to) => opened.add(to);
      rig.bar
        ..addListener(onState)
        ..addListener(onState)
        ..addOpenListener(onOpen)
        ..addOpenListener(onOpen);
      rig.player.play(_voice);
      rig.bar.open();
      expect(states, 1);
      expect(opened, hasLength(1));
      rig.bar
        ..removeListener(onState)
        ..removeOpenListener(onOpen)
        ..open()
        ..toggle();
      expect(states, 1);
      expect(opened, hasLength(1));
    });
  });

  group('B-25: once disposed', () {
    test('it lets go of the player, the line and what is known', () {
      final slot = _HeldSlot();
      final rig = PlayerBarRig(
        policy: PlayerBarPolicy.desktop,
        player: _HeldPlayer(slot),
      )..bar;
      slot.state.value = PlaybackSlotState$Playing(
        _song,
        duration: _song.duration,
      );
      rig.bar
        ..beginSeek()
        ..dispose()
        ..dispose();
      expect(rig.bar.isDisposed, isTrue);
      expect(slot.log, ['hold, silent', 'release']);
      expect(slot.isListened, isFalse);
      expect(rig.facts[_song.key]!.isListened, isFalse);
    });

    test('every call does nothing, and no wait ends', () {
      fakeAsync((time) {
        final rig = PlayerBarRig(policy: PlayerBarPolicy.desktop)..bar;
        rig.player.play(_song);
        rig.bar
          ..slideSpeed(2)
          ..hoverText(isOver: true)
          ..dispose();
        rig.told.clear();
        rig.bar
          ..toggle()
          ..next()
          ..previous()
          ..close()
          ..open()
          ..chooseOrder(PlaybackOrder.reversed)
          ..cycleRepeat()
          ..tapSpeed()
          ..holdSpeed()
          ..hoverSpeed()
          ..pickSpeed(2)
          ..slideSpeed(2)
          ..endSpeedSlide()
          ..closeSpeedMenu()
          ..beginSeek()
          ..seekTo(Duration.zero)
          ..endSeek()
          ..cancelSeek()
          ..hoverText(isOver: true)
          ..setVolume(0.1)
          ..setMuted(isMuted: true)
          ..addListener(() {})
          ..isSuppressed = true
          ..filter = null
          ..policy = PlayerBarPolicy.web;
        time.elapse(const Duration(seconds: 5));
        expect(rig.told, isEmpty);
        expect(rig.opened, isEmpty);
        final state = rig.player.music.state.value;
        expect(state, isA<PlaybackSlotState$Playing>());
        expect(state.speed, 1);
        expect(state.order, PlaybackOrder.normal);
        expect(rig.player.volume.value.isMuted, isFalse);
      });
    });

    test('an answer of the host comes too late', () async {
      final answer = Completer<bool>();
      final rig = PlayerBarRig(mayAct: (action, item) => answer.future)..bar;
      rig.player.play(_voice);
      rig.bar
        ..close()
        ..dispose();
      answer.complete(true);
      await pumpEventQueue();
      expect(rig.player.voice.state.value.item, _voice);
    });
  });
}

final class _OneWord implements PlayerBarTextRule {
  const _OneWord();

  @override
  PlayerBarText textOf(SoundKind kind, PlayerBarFacts facts) => PlayerBarText([
    PlayerBarLine([PlayerBarWord.kind(kind)]),
  ]);
}

final class _Slower implements PlayerBarSpeedTap {
  const _Slower();

  @override
  double? next(double speed, {required double other}) => speed - 0.1;
}

/// A music slot that writes down how its position is held and moved.
final class _HeldSlot implements PlaybackSlot {
  final List<String> log = [];

  @override
  final ValueNotifier<PlaybackSlotState> state = ValueNotifier(
    const PlaybackSlotState$Empty(),
  );

  /// Whether anything still listens to it.
  // The test's own notifier: this only reads it.
  // ignore: invalid_use_of_protected_member
  bool get isListened => state.hasListeners;

  @override
  PlaybackSlotKind get kind => PlaybackSlotKind.music;

  @override
  Duration get position => Duration.zero;

  @override
  void holdPosition({bool pauses = false}) =>
      log.add(pauses ? 'hold, silent' : 'hold');

  @override
  void releasePosition({bool plays = false}) =>
      log.add(plays ? 'release, plays' : 'release');

  @override
  void seekTo(Duration position) => log.add('seek $position');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A player with [music] alone.
final class _HeldPlayer implements SharedPlayer {
  _HeldPlayer(this.music);

  @override
  final _HeldSlot music;

  @override
  final PlaybackSlot voice = FakeSharedPlayer().voice;

  @override
  late final ValueListenable<PlaybackSlot?> foremost = ValueNotifier(music);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
