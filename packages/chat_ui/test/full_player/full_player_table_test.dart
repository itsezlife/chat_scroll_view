/// The full player's machine, one case per row of the table.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart';

import 'full_player_rig.dart';

void main() {
  FullPlayerPolicy android({FullPlayerListRule? list}) =>
      FullPlayerPolicy.android.copyWith(list: list == null ? null : () => list);

  /// Runs [body] over a rig that plays, in time a test moves.
  void timed(
    String name,
    void Function(FakeAsync async, FullPlayerRig rig) body, {
    FullPlayerRig Function()? rig,
  }) => test(
    name,
    () => fakeAsync((async) {
      final made = rig?.call() ?? FullPlayerRig();
      unawaited(made.open());
      async.elapse(const Duration(milliseconds: 5));
      body(async, made);
    }),
  );

  group('F-01 to F-04: which item', () {
    test('music opens it, its end closes it', () async {
      final rig = FullPlayerRig();
      expect(rig.isClosed, isTrue);
      await rig.open();
      expect(rig.shown.item, rig.songs[2]);
      expect(rig.shown.phase, PlayerBarPhase.playing);
      expect(rig.shown.text.lines, hasLength(2));
      rig.player.music.close();
      expect(rig.isClosed, isTrue);
    });

    test('a voice alone does not open it', () {
      final rig = FullPlayerRig()..full;
      rig.player.play(FullPlayerRig.voice);
      expect(rig.isClosed, isTrue);
    });

    for (final closes in [true, false]) {
      test('a voice over it ${closes ? 'closes' : 'leaves'} it', () async {
        final rig = FullPlayerRig(
          policy: FullPlayerPolicy.android.copyWith(closesUnderVoice: closes),
        );
        await rig.open();
        rig.player.play(FullPlayerRig.voice);
        expect(rig.isClosed, closes);
        rig.player.voice.close();
        expect(rig.shown.item, rig.songs[2]);
      });
    }
  });

  test('F-05: toggle pauses, plays, tries again', () async {
    final rig = FullPlayerRig();
    rig.full.toggle();
    await rig.open();
    rig.full.toggle();
    expect(rig.shown.phase, PlayerBarPhase.paused);
    rig.full.toggle();
    expect(rig.shown.phase, PlayerBarPhase.playing);
    rig.player.music.show(
      PlaybackSlotState$Failed(rig.songs[2], PlaybackProblem.missing),
    );
    expect(rig.shown.phase, PlayerBarPhase.failed);
    expect(rig.shown.problem, PlaybackProblem.missing);
    rig.full.toggle();
    expect(rig.shown.phase, PlayerBarPhase.playing);
  });

  group('F-06 to F-10: the step buttons', () {
    test('lead to the neighbours, by the queue\'s direction', () async {
      final rig = FullPlayerRig();
      await rig.open();
      expect(rig.shown.controls, contains(FullPlayerControl.next));
      rig.full.next();
      expect(rig.shown.item, rig.songs[1]);
      rig.full.previous();
      expect(rig.shown.item, rig.songs[2]);
    });

    timed('a short press is a step', (async, rig) {
      rig.full.pressStep(isForward: true);
      async.elapse(const Duration(milliseconds: 200));
      rig.full.releaseStep();
      expect(rig.shown.item, rig.songs[1]);
      rig.full.releaseStep();
      expect(rig.shown.item, rig.songs[1]);
    });

    timed('a long one scans until it is let go, and is no step', (async, rig) {
      rig.full.pressStep(isForward: true);
      async.elapse(const Duration(milliseconds: 300));
      expect(rig.player.music.scanRate, 4);
      expect(rig.full.isScanning, isTrue);
      async.elapse(const Duration(seconds: 2));
      expect(rig.player.music.scanRate, 7);
      rig.full.releaseStep();
      expect(rig.player.music.scanRate, isNull);
      expect(rig.full.isScanning, isFalse);
      expect(rig.shown.item, rig.songs[2]);
    });

    timed('a press that moves away does nothing', (async, rig) {
      rig.full
        ..pressStep(isForward: true)
        ..cancelStep();
      async.elapse(const Duration(seconds: 1));
      rig.full.releaseStep();
      expect(rig.player.music.scanRate, isNull);
      expect(rig.shown.item, rig.songs[2]);
    });

    timed('during a scan nothing else moves the track', (async, rig) {
      rig.full.pressStep(isForward: true);
      async.elapse(const Duration(milliseconds: 300));
      rig.full
        ..pressStep(isForward: false)
        ..next()
        ..previous()
        ..beginSeek()
        ..seekTo(const Duration(minutes: 1));
      expect(rig.shown.item, rig.songs[2]);
      expect(rig.shown.seekPosition, isNull);
      expect(rig.player.music.scanRate, 4);
      rig.full.releaseStep();
    });

    timed('during a seek the buttons do nothing', (async, rig) {
      rig.full
        ..beginSeek()
        ..next()
        ..pressStep(isForward: true);
      async.elapse(const Duration(seconds: 1));
      expect(rig.player.music.scanRate, isNull);
      rig.full.releaseStep();
      expect(rig.shown.item, rig.songs[2]);
    });

    timed(
      'without a scan a press is a step however long',
      (async, rig) {
        rig.full.pressStep(isForward: false);
        async.elapse(const Duration(seconds: 2));
        rig.full.releaseStep();
        expect(rig.shown.item, rig.songs[3]);
      },
      rig: () => FullPlayerRig(
        policy: FullPlayerPolicy.android.copyWith(
          queue: const PlaybackQueueRules(),
        ),
      ),
    );
  });

  group('F-11 to F-13: order and repeat', () {
    test('chosen, and reset by the active one', () async {
      final rig = FullPlayerRig();
      await rig.open();
      rig.full
        ..chooseOrder(PlaybackOrder.reversed)
        ..chooseRepeat(PlaybackRepeat.one);
      expect(rig.shown.order, PlaybackOrder.reversed);
      expect(rig.shown.repeat, PlaybackRepeat.one);
      rig.full
        ..chooseOrder(PlaybackOrder.reversed)
        ..chooseRepeat(PlaybackRepeat.one);
      expect(rig.shown.order, PlaybackOrder.normal);
      expect(rig.shown.repeat, PlaybackRepeat.off);
    });

    test('the active one stays where it does not reset', () async {
      final rig = FullPlayerRig(policy: FullPlayerPolicy.ios);
      await rig.open();
      rig.full
        ..chooseOrder(PlaybackOrder.shuffled)
        ..chooseOrder(PlaybackOrder.shuffled);
      expect(rig.shown.order, PlaybackOrder.shuffled);
    });

    test('cycled through what is offered', () async {
      final rig = FullPlayerRig(policy: FullPlayerPolicy.ios);
      await rig.open();
      final orders = <PlaybackOrder>[];
      final repeats = <PlaybackRepeat>[];
      for (var i = 0; i < 3; i++) {
        rig.full
          ..cycleOrder()
          ..cycleRepeat();
        orders.add(rig.shown.order);
        repeats.add(rig.shown.repeat);
      }
      expect(orders, [
        PlaybackOrder.reversed,
        PlaybackOrder.shuffled,
        PlaybackOrder.normal,
      ]);
      expect(repeats, [
        PlaybackRepeat.one,
        PlaybackRepeat.all,
        PlaybackRepeat.off,
      ]);
    });

    test('what is not offered cannot be chosen', () async {
      final rig = FullPlayerRig(
        policy: FullPlayerPolicy.android.copyWith(
          queue: const PlaybackQueueRules(),
        ),
      );
      await rig.open();
      rig.full
        ..chooseOrder(PlaybackOrder.shuffled)
        ..chooseRepeat(PlaybackRepeat.all)
        ..cycleOrder()
        ..cycleRepeat();
      expect(rig.shown.order, PlaybackOrder.normal);
      expect(rig.shown.repeat, PlaybackRepeat.off);
      expect(rig.shown.controls, isNot(contains(FullPlayerControl.order)));
      expect(rig.shown.controls, isNot(contains(FullPlayerControl.repeat)));
    });
  });

  group('F-14: speed', () {
    test('a tap goes through the steps and says so', () async {
      final rig = FullPlayerRig();
      await rig.open();
      rig.full.tapSpeed();
      expect(rig.shown.speed, 1.5);
      expect(rig.notices, [const PlayerBarNotice.speed(1.5)]);
    });

    test('a hold opens the menu, a pick and the slider set it', () async {
      final rig = FullPlayerRig();
      await rig.open();
      rig.full.holdSpeed();
      expect(rig.menus, 1);
      rig.full.pickSpeed(2);
      expect(rig.shown.speed, 2);
      rig.notices.clear();
      rig.full
        ..slideSpeed(2.4)
        ..slideSpeed(2.6);
      expect(rig.shown.speed, 2.6);
      expect(rig.notices, isEmpty);
      rig.full.closeSpeedMenu();
      expect(rig.notices, [const PlayerBarNotice.speed(2.6)]);
    });

    test('a short track, and one of no known length, has no button', () async {
      for (final length in [const Duration(minutes: 9), null]) {
        final rig = FullPlayerRig();
        await rig.open();
        rig.player.play(FullPlayerRig.song(9, length: length));
        expect(rig.shown.controls, isNot(contains(FullPlayerControl.speed)));
        rig.full.tapSpeed();
        expect(rig.shown.speed, 1);
      }
      final rig = FullPlayerRig();
      await rig.open();
      rig.player.play(
        FullPlayerRig.song(9, length: const Duration(minutes: 10)),
      );
      expect(rig.shown.controls, contains(FullPlayerControl.speed));
    });
  });

  group('F-15 to F-17: the line', () {
    test('the item moves when the line is let go', () async {
      final rig = FullPlayerRig();
      await rig.open();
      rig.full
        ..beginSeek()
        ..seekTo(const Duration(minutes: 5));
      expect(rig.shown.seekPosition, const Duration(minutes: 5));
      expect(rig.full.position, const Duration(minutes: 5));
      expect(rig.player.music.position, Duration.zero);
      rig.full.endSeek();
      expect(rig.player.music.position, const Duration(minutes: 5));
      expect(rig.shown.seekPosition, isNull);
    });

    test('given up, it stays; past an end, it stops there', () async {
      final rig = FullPlayerRig();
      await rig.open();
      rig.full
        ..beginSeek()
        ..seekTo(const Duration(hours: 5));
      expect(rig.shown.seekPosition, const Duration(minutes: 20));
      rig.full.cancelSeek();
      expect(rig.shown.seekPosition, isNull);
      expect(rig.player.music.position, Duration.zero);
    });

    test('a track of no known length has no line', () async {
      final rig = FullPlayerRig();
      await rig.open();
      rig.player.play(FullPlayerRig.song(9, length: null));
      expect(rig.shown.controls, isNot(contains(FullPlayerControl.seek)));
      rig.full
        ..beginSeek()
        ..seekTo(const Duration(seconds: 1));
      expect(rig.shown.seekPosition, isNull);
    });

    test('another item drops it', () async {
      final rig = FullPlayerRig();
      await rig.open();
      rig.full
        ..beginSeek()
        ..seekTo(const Duration(minutes: 5));
      rig.player.music.next();
      expect(rig.shown.seekPosition, isNull);
      rig.full.endSeek();
      expect(rig.player.music.position, Duration.zero);
    });

    test('the buffered ranges are told where there is a line', () async {
      final ranges = [
        PlayerTimeRange(Duration.zero, const Duration(minutes: 3)),
      ];
      for (final (policy, expected) in [
        (FullPlayerPolicy.android, ranges),
        (FullPlayerPolicy.desktop, const <PlayerTimeRange>[]),
      ]) {
        final rig = FullPlayerRig(policy: policy);
        await rig.open();
        rig.player.music.show(
          PlaybackSlotState$Playing(
            rig.songs[2],
            duration: const Duration(minutes: 20),
            buffered: ranges,
          ),
        );
        expect(rig.shown.buffered, expected);
      }
    });
  });

  group('F-18 to F-22: the list', () {
    test('one track is no list where two are asked for', () async {
      final rig = FullPlayerRig(count: 1);
      await rig.open(at: 0);
      expect(rig.shown.list, isNull);
      final one = FullPlayerRig(count: 1, policy: FullPlayerPolicy.ios);
      await one.open(at: 0);
      expect(one.rows, [0]);
    });

    test('newest first, turned over by the reversed order', () async {
      final rig = FullPlayerRig();
      await rig.open();
      rig.full.showRows(0, 9);
      await FullPlayerRig.settle();
      expect(rig.rows, [4, 3, 2, 1, 0]);
      rig.full.chooseOrder(PlaybackOrder.reversed);
      expect(rig.rows, [0, 1, 2, 3, 4]);
    });

    test('another account\'s item has none on a panel', () async {
      final rig = FullPlayerRig(policy: FullPlayerPolicy.desktop);
      rig.elsewhere.add(rig.songs[2].key);
      await rig.open();
      expect(rig.shown.list, isNull);
    });

    test('a list the host made is shown as it plays', () async {
      final rig = FullPlayerRig()..full;
      rig.player.play(
        rig.songs[3],
        queue: PlaybackList([rig.songs[3], rig.songs[1], rig.songs[4]]),
      );
      expect(rig.rows, [3, 1, 4]);
      expect(rig.shown.list!.below, PlaybackSide.end);
    });

    test('a pressed row plays from the same queue, the playing one '
        'pauses', () async {
      final rig = FullPlayerRig();
      await rig.open();
      final queue = rig.player.music.queue.value;
      rig.full.play(rig.songs[1]);
      expect(rig.shown.item, rig.songs[1]);
      expect(rig.player.music.queue.value, same(queue));
      rig.full.play(rig.songs[1]);
      expect(rig.shown.phase, PlayerBarPhase.paused);
    });

    test('rows near an end have the next page loaded, one at a time', () async {
      final rig = FullPlayerRig(
        count: 60,
        policy: android(list: const FullPlayerListRule(pagesWithin: 1)),
      );
      await rig.open(at: 30);
      final before = rig.rows;
      final asked = rig.source.requests.length;
      rig.full.showRows(1, 1);
      expect(rig.source.requests, hasLength(asked), reason: 'no end in view');
      rig.full.showRows(before.length - 1, before.length - 1);
      rig.full.showRows(before.length - 1, before.length - 1);
      expect(rig.source.requests, hasLength(asked + 1));
      expect(rig.shown.list!.below, PlaybackSide.loading);
      await FullPlayerRig.settle();
      expect(rig.rows, [...before, before.last - 1, before.last - 2]);
      await FullPlayerRig.settle();
      expect(
        rig.source.requests,
        hasLength(asked + 1),
        reason: 'the rows in view are no longer near the end',
      );
    });

    test('a side that failed waits for a retry', () async {
      final rig = FullPlayerRig(
        count: 60,
        policy: android(list: const FullPlayerListRule(pagesWithin: 1)),
      );
      await rig.open(at: 30);
      final before = rig.rows;
      rig.source.failNext = Exception('no net');
      rig.full.showRows(before.length - 1, before.length - 1);
      await FullPlayerRig.settle();
      expect(rig.shown.list!.below, PlaybackSide.failed);
      final asked = rig.source.requests.length;
      rig.full.showRows(before.length - 1, before.length - 1);
      expect(rig.source.requests, hasLength(asked));
      rig.full.retry();
      await FullPlayerRig.settle();
      expect(rig.rows.length, greaterThan(before.length));
    });
  });

  group('F-23 to F-25: the search', () {
    FullPlayerRig long({int count = 30, int upTo = 2000}) => FullPlayerRig(
      count: count,
      policy: android(
        list: FullPlayerListRule(
          pagesWithin: 1,
          search: FullPlayerSearchRule(upTo: upTo),
        ),
      ),
    );

    timed('waits for a rest, then filters what is loaded', (async, rig) {
      final whole = rig.rows;
      rig.full.search('owl');
      async.elapse(const Duration(milliseconds: 200));
      rig.full.search(' owls ');
      async.elapse(const Duration(milliseconds: 299));
      expect(rig.rows, whole);
      async.elapse(const Duration(milliseconds: 1));
      expect(rig.shown.list!.query, 'owls');
      expect(rig.rows, whole.where((id) => id.isOdd));
      rig.full.search('');
      expect(rig.rows, containsAll(whole));
      expect(rig.shown.list!.query, isEmpty);
    });

    timed('pages on until its end is out of view', (async, rig) {
      rig.full.search('Song 3');
      async.elapse(const Duration(milliseconds: 300));
      // Nothing yet: it goes on by itself.
      async.elapse(const Duration(milliseconds: 50));
      expect(rig.rows, contains(3));
      expect(rig.shown.list!.below, PlaybackSide.end);
    }, rig: long);

    timed('goes no further than its bound', (async, rig) {
      rig.full.search('nothing like it');
      async.elapse(const Duration(seconds: 2));
      expect(rig.rows, isEmpty);
      expect(rig.shown.list!.below, PlaybackSide.end);
      final loaded =
          (rig.player.music.queue.value! as PlaybackSourceQueue).items;
      expect(loaded.length, inInclusiveRange(20, 24));
    }, rig: () => long(count: 300, upTo: 20));

    timed('follows what comes and goes', (async, rig) {
      rig.full.search('larks');
      async.elapse(const Duration(seconds: 1));
      final found = rig.rows;
      rig.source.remove(rig.songs[found.last].key);
      expect(rig.rows, found.take(found.length - 1));
    });

    timed(
      'a list without a search has none',
      (async, rig) {
        rig.full.search('owls');
        async.elapse(const Duration(seconds: 1));
        expect(rig.shown.list!.query, isEmpty);
      },
      rig: () => FullPlayerRig(policy: FullPlayerPolicy.ios),
    );

    timed(
      'a host matches by its own rule',
      (async, rig) {
        rig.full.search('4');
        async.elapse(const Duration(seconds: 1));
        expect(rig.rows, [2]);
      },
      rig: () => FullPlayerRig(
        policy: android(
          list: const FullPlayerListRule(
            search: FullPlayerSearchRule(match: _HalfOf()),
          ),
        ),
      ),
    );
  });

  group('F-26, F-27: the actions', () {
    test('a closed gate hides its action, one without a gate too', () async {
      final rig = FullPlayerRig(
        gated: {
          FullPlayerAction.forward,
          FullPlayerAction.share,
          FullPlayerAction.showInChat,
        },
      );
      await rig.open();
      expect(rig.shown.actions, {
        FullPlayerAction.forward,
        FullPlayerAction.share,
        FullPlayerAction.showInChat,
      });
      rig.gates[FullPlayerAction.forward]!.value = false;
      expect(rig.shown.actions, isNot(contains(FullPlayerAction.forward)));
      rig.full
        ..act(FullPlayerAction.forward)
        ..act(FullPlayerAction.save);
      expect(rig.asked, isEmpty);
      rig.gates[FullPlayerAction.forward]!.value = true;
      rig.full.act(FullPlayerAction.forward);
      expect(rig.asked, [(FullPlayerAction.forward, rig.songs[2])]);
    });

    test('one the platform does not offer stays away', () async {
      final rig = FullPlayerRig(policy: FullPlayerPolicy.ios);
      await rig.open();
      expect(rig.shown.actions, {FullPlayerAction.share});
    });

    test('a row has its own', () async {
      final rig = FullPlayerRig();
      await rig.open();
      expect(rig.full.actionsOf(rig.songs[1]), {...FullPlayerAction.values});
      rig.full.act(FullPlayerAction.save, item: rig.songs[1]);
      expect(rig.asked, [(FullPlayerAction.save, rig.songs[1])]);
    });

    test('a burst asks once, until the host is done', () async {
      final done = Completer<void>();
      var asks = 0;
      final rig = FullPlayerRig(
        onAction: (action, item) {
          asks++;
          return done.future;
        },
      );
      await rig.open();
      for (var i = 0; i < 5; i++) {
        rig.full.act(FullPlayerAction.forward);
      }
      expect(asks, 1);
      done.complete();
      await FullPlayerRig.settle();
      rig.full.act(FullPlayerAction.forward);
      expect(asks, 2);
    });

    test('an action that failed does not lock the others', () async {
      var asks = 0;
      final rig = FullPlayerRig(
        onAction: (action, item) {
          asks++;
          return Future<void>.error(Exception('no'));
        },
      );
      await rig.open();
      await runZonedGuarded(() async {
        rig.full.act(FullPlayerAction.forward);
        await FullPlayerRig.settle();
      }, (_, _) {});
      rig.full.dispose();
      expect(asks, 1);
    });
  });

  test('F-28: cast shows while there is a device', () async {
    final rig = FullPlayerRig(hasCast: true);
    await rig.open();
    expect(rig.shown.cast, const PlayerCastState.unavailable());
    rig.full.chooseCast();
    expect(rig.cast.chosen, isEmpty);
    rig.cast.state.value = const PlayerCastState.connected('Kitchen');
    expect(rig.shown.cast, const PlayerCastState.connected('Kitchen'));
    rig.full.chooseCast();
    expect(rig.cast.chosen, [rig.songs[2]]);
    final without = FullPlayerRig();
    await without.open();
    without.full.chooseCast();
    expect(without.shown.cast, const PlayerCastState.unavailable());
  });

  group('F-29, F-30: the panel goes', () {
    timed('a while after the pointer left, unless it is back', (async, rig) {
      rig.full.hoverPanel(isOver: false);
      async.elapse(const Duration(milliseconds: 200));
      rig.full.hoverPanel(isOver: true);
      async.elapse(const Duration(seconds: 1));
      expect(rig.closes, 0);
      rig.full.hoverPanel(isOver: false);
      async.elapse(const Duration(milliseconds: 300));
      expect(rig.closes, 1);
    });

    timed('later after a press in it', (async, rig) {
      rig.full
        ..play(rig.songs[1])
        ..hoverPanel(isOver: false);
      async.elapse(const Duration(milliseconds: 2900));
      expect(rig.closes, 0);
      async.elapse(const Duration(milliseconds: 100));
      expect(rig.closes, 1);
      rig.full.hoverPanel(isOver: false);
      async.elapse(const Duration(milliseconds: 300));
      expect(rig.closes, 2);
    });
  });

  test('F-31: disposed, it lets go of the player and says nothing', () async {
    final rig = FullPlayerRig();
    await rig.open();
    rig.full
      ..beginSeek()
      ..seekTo(const Duration(minutes: 1))
      ..dispose()
      ..dispose();
    rig.told.clear();
    rig.full
      ..toggle()
      ..next()
      ..endSeek()
      ..play(rig.songs[1])
      ..act(FullPlayerAction.forward)
      ..search('x')
      ..addListener(() => fail('told'));
    rig.player.music.pause();
    expect(rig.told, isEmpty);
    expect(rig.asked, isEmpty);
    expect(rig.player.music.state.value.item, rig.songs[2]);
  });

  test('a listener added twice hears once', () async {
    final rig = FullPlayerRig();
    await rig.open();
    var heard = 0;
    void hear() => heard++;
    rig.full
      ..addListener(hear)
      ..addListener(hear)
      ..toggle();
    expect(heard, 1);
    rig.full
      ..removeListener(hear)
      ..toggle();
    expect(heard, 1);
  });

  group('a host with another design', () {
    test('changes the rules while it is open', () async {
      final rig = FullPlayerRig(policy: FullPlayerPolicy.desktop);
      await rig.open();
      expect(rig.shown.actions, isEmpty);
      rig.full.policy = FullPlayerPolicy.android;
      expect(rig.shown.actions, {...FullPlayerAction.values});
      rig.gates[FullPlayerAction.save]!.value = false;
      expect(rig.shown.actions, isNot(contains(FullPlayerAction.save)));
    });

    test('shows a queue of its own', () async {
      final songs = [for (var i = 0; i < 3; i++) FullPlayerRig.song(i)];
      final rig = FullPlayerRig(windowOf: (_) => _Window(songs));
      await rig.open();
      expect(rig.rows, [2, 1, 0]);
    });

    test('chooses its own form, controls and actions', () async {
      final rig = FullPlayerRig(
        policy: FullPlayerPolicy.android.copyWith(
          hasSteps: false,
          seek: () => null,
          speed: () => null,
          list: () => null,
          actions: const {FullPlayerAction.showInChat},
          form: const FullPlayerFormRule$None(),
        ),
      );
      await rig.open();
      expect(rig.shown.controls, {
        FullPlayerControl.order,
        FullPlayerControl.repeat,
      });
      expect(rig.shown.list, isNull);
      expect(rig.shown.actions, {FullPlayerAction.showInChat});
    });
  });
}

/// Finds the track whose number is half the query.
@immutable
final class _HalfOf implements FullPlayerMatch {
  const _HalfOf();

  @override
  bool matches(String query, PlayerBarFacts facts) =>
      facts.title == 'Song ${int.parse(query) ~/ 2}';
}

final class _Window implements FullPlayerWindow {
  const _Window(this.items);

  @override
  final List<PlaybackItem> items;

  @override
  bool get isByTime => true;

  @override
  PlaybackSide sideOf(PlaybackEnd end) => PlaybackSide.end;

  @override
  void loadMore(PlaybackEnd end) {}
}
