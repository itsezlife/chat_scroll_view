/// A round video in a chat list: what a tap, a drag on its ring and a held
/// side do, what each leaves to the message, and what a screen reader and a
/// volume key find.
///
/// **Seam:** `MessageMediaView` rows of a mounted `ChatScrollView` under a
/// `MediaItemPlaybackScope` with `FakeMediaItemPlayback`.
library;

import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/src/paint/media_round_painters.dart';

import '../support/row_chat.dart';

const _id = MediaItemId('round');
const _android = MessageMediaPolicy.android();
const _ios = MessageMediaPolicy.ios();
const _desktop = MessageMediaPolicy.desktop();
final _web = MessageMediaPolicy.web(platform: TargetPlatform.macOS);
const _loopKey = ValueKey('round-loop');
const _scanKey = ValueKey('round-scan');

void main() {
  late RowChat chat;
  setUp(() => chat = RowChat());

  Rect circle(WidgetTester tester) => tester.getRect(find.byKey(_loopKey));

  // The point of the ring [share] of the way round, [inset] from the edge.
  Offset ring(WidgetTester tester, double share, {double inset = 12}) {
    final at = circle(tester);
    final angle = share * 2 * math.pi;
    return at.center +
        Offset(math.sin(angle), -math.cos(angle)) * (at.width / 2 - inset);
  }

  Future<void> run(WidgetTester tester, int ms) async {
    for (var at = 0; at < ms; at += 20) {
      await tester.pump(const Duration(milliseconds: 20));
      chat.later(const Duration(milliseconds: 20));
    }
  }

  Future<void> mount(
    WidgetTester tester, {
    MessageMediaPolicy policy = _android,
    MediaItem? item,
    MediaPlaybackPhase? phase,
    Map<MediaItemId, MediaTranscript> transcripts = const {},
    int count = 1,
  }) async {
    await chat.pump(
      tester,
      items: [item ?? MediaItemFixtures.round()],
      policy: policy,
      transcripts: transcripts,
      count: count,
    );
    if (phase != null) {
      chat.playback.put(
        _id,
        MediaPlaybackState.active(
          phase,
          position: const Duration(seconds: 3),
          duration: const Duration(seconds: 12),
        ),
      );
    }
    await run(tester, 400);
  }

  // How far round the ring is drawn.
  double drawn(WidgetTester tester) =>
      (tester
                  .widget<CustomPaint>(find.byKey(const ValueKey('round-ring')))
                  .painter!
              as MediaRoundRingPainter)
          .motion
          .value
          .progress;

  List<Object?> seeks() => [
    for (final it in chat.playback.intents)
      if (it.name == 'seek') it.value,
  ];

  testWidgets('a tap in the circle plays and pauses it; a burst does it '
      'once; beside the circle it is the message\'s', (tester) async {
    await mount(tester);
    final centre = circle(tester).center;
    expect(chat.partAt(centre), MediaPart.content);
    expect(chat.partAt(circle(tester).topLeft + const Offset(4, 4)), isNull);
    for (var tap = 0; tap < 6; tap++) {
      await chat.tap(tester, centre);
      chat.later(const Duration(milliseconds: 60));
    }
    expect(chat.intents, ['toggle']);
    expect(chat.opened, isEmpty);
    chat.later();
    await chat.tap(tester, centre);
    expect(chat.intents, ['toggle', 'toggle']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('one that is seen once opens where it plays', (tester) async {
    await mount(
      tester,
      policy: _ios,
      item: MediaItemFixtures.round(lifetime: MediaLifetime.once),
    );
    await chat.tap(tester, circle(tester).center);
    expect(chat.intents, isEmpty);
    expect(chat.opened, hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  group('V-30: the ring', () {
    testWidgets('android: a finger holds it from its press on, only while it '
        'is paused, and it plays after', (tester) async {
      await mount(tester, phase: MediaPlaybackPhase.playing);
      var finger = await tester.startGesture(ring(tester, .5));
      await finger.moveTo(ring(tester, .6));
      await finger.up();
      expect(seeks(), isEmpty);
      chat.playback.intents.clear();

      await mount(tester, phase: MediaPlaybackPhase.paused);
      finger = await tester.startGesture(ring(tester, .5));
      await tester.pump();
      expect(chat.intents.take(2), ['beginScrub', 'seek']);
      expect(seeks().single, closeTo(.5, .01));
      // It follows, at most every 100 ms.
      chat.later(const Duration(milliseconds: 40));
      await finger.moveTo(ring(tester, .6));
      expect(seeks(), hasLength(1));
      chat.later(const Duration(milliseconds: 100));
      await finger.moveTo(ring(tester, .75));
      expect(seeks().last, closeTo(.75, .01));
      await finger.up();
      expect(chat.playback.intents.last, (
        name: 'endScrub',
        id: _id,
        value: true,
      ));
      expect(chat.selection.selectedIds, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('one tick each time the hold goes over the top', (
      tester,
    ) async {
      final sink = RecordingChromeCueSink();
      ChromeCues.bind(ChromeCues(table: ChromeCueTable.android, sink: sink));
      addTearDown(ChromeCues.unbind);
      await mount(tester, phase: MediaPlaybackPhase.paused);
      final finger = await tester.startGesture(ring(tester, .9));
      await run(tester, 40);
      for (final (share, ticks) in [
        (.97, 0),
        (.02, 1),
        (.06, 1),
        (.98, 2),
        (.8, 2),
      ]) {
        await finger.moveTo(ring(tester, share));
        await run(tester, 40);
        expect(sink.moments, List.filled(ticks, ChromeMoment.roundSeamCrossed));
      }
      await finger.up();
      await tester.pumpWidget(const SizedBox());
    });

    for (final (name, policy, phase, share, want) in [
      ('ios', _ios, MediaPlaybackPhase.playing, .25, .25),
      ('ios to the very end', _ios, MediaPlaybackPhase.paused, .999, .99),
      ('desktop', _desktop, MediaPlaybackPhase.paused, .75, .75),
      ('desktop, playing', _desktop, MediaPlaybackPhase.playing, .75, null),
      ('web', _web, MediaPlaybackPhase.paused, .75, null),
    ]) {
      testWidgets('a tap on it, $name', (tester) async {
        await mount(tester, policy: policy, phase: phase);
        await tester.tapAt(ring(tester, share), kind: PointerDeviceKind.mouse);
        await tester.pump();
        if (want == null) {
          expect(seeks(), isEmpty);
          expect(chat.intents, ['toggle']);
        } else {
          expect(seeks().last, closeTo(want, .01));
          expect(chat.intents, isNot(contains('setSpeed')));
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  group('the ring of one that is paused goes where', () {
    // At rest, as a user finds it: nothing asks for a frame any more.
    Future<void> rests(WidgetTester tester) async {
      await mount(tester, phase: MediaPlaybackPhase.paused);
      await run(tester, 600);
      expect(drawn(tester), closeTo(.25, .001));
    }

    for (final (side, forward) in [('right', true), ('left', false)]) {
      testWidgets('its $side side is held', (tester) async {
        await rests(tester);
        final at = circle(tester);
        final finger = await tester.startGesture(
          forward
              ? at.centerRight - const Offset(56, 0)
              : at.centerLeft + const Offset(56, 0),
        );
        await run(tester, 900);
        expect(chat.intents, isNot(contains('beginScrub')));
        final held = drawn(tester);
        expect(held, forward ? greaterThan(.26) : lessThan(.24));
        await run(tester, 200);
        expect(drawn(tester), forward ? greaterThan(held) : lessThan(held));
        await finger.up();
        await run(tester, 200);
        expect(drawn(tester), closeTo(seeks().last! as double, .001));
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('it is dragged, however long', (tester) async {
      await rests(tester);
      final finger = await tester.startGesture(ring(tester, .3));
      await run(tester, 1000);
      await finger.moveTo(ring(tester, .5));
      await run(tester, 200);
      expect(drawn(tester), closeTo(.5, .01));
      await finger.up();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('somebody else moves it', (tester) async {
      await rests(tester);
      chat.playback.put(
        _id,
        const MediaPlaybackState.active(
          MediaPlaybackPhase.paused,
          position: Duration(seconds: 9),
          duration: Duration(seconds: 12),
        ),
      );
      await run(tester, 40);
      expect(drawn(tester), closeTo(.75, .001));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('V-30, P-28: a held side', () {
    testWidgets('runs a playing one forward, faster with time, and tells how '
        'far', (tester) async {
      await mount(tester, phase: MediaPlaybackPhase.playing);
      final finger = await tester.startGesture(
        circle(tester).centerRight - const Offset(30, 0),
      );
      await run(tester, 600);
      expect(chat.playback.intents.last, (name: 'scan', id: _id, value: 4.0));
      expect(find.byKey(_scanKey), findsOneWidget);
      await run(tester, 2100);
      expect(chat.playback.intents.last.value, 7.0);
      await finger.up();
      expect(chat.playback.intents.last, (name: 'scan', id: _id, value: null));
      await run(tester, 400);
      expect(find.byKey(_scanKey), findsNothing);
      expect(chat.intents.where((it) => it == 'toggle'), isEmpty);
      expect(chat.selection.selectedIds, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('runs it back in jumps, the ring with it', (tester) async {
      await mount(tester, phase: MediaPlaybackPhase.playing);
      final finger = await tester.startGesture(
        circle(tester).centerLeft + const Offset(30, 0),
      );
      await run(tester, 1000);
      expect(chat.intents, isNot(contains('scan')));
      expect(seeks(), isNotEmpty);
      expect(seeks().last, lessThan(.25));
      await finger.up();
      await run(tester, 400);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('its middle, one at rest, and one in another platform\'s '
        'preset leave the hold to the message', (tester) async {
      Future<void> hold(Offset at) async {
        final finger = await tester.startGesture(at);
        await run(tester, 700);
        await finger.up();
        await run(tester, 200);
      }

      await mount(tester, phase: MediaPlaybackPhase.playing);
      await hold(circle(tester).center);
      expect(chat.selection.selectedIds, {0});
      chat.selection.clear();
      await tester.pump();
      chat.playback.put(_id, const MediaPlaybackState.idle());
      await run(tester, 400);
      await hold(circle(tester).centerRight - const Offset(20, 0));
      expect(chat.selection.selectedIds, {0});
      await mount(tester, policy: _ios, phase: MediaPlaybackPhase.playing);
      await hold(circle(tester).centerRight - const Offset(20, 0));
      expect(chat.selection.selectedIds, {0});
      expect(chat.intents, isNot(contains('scan')));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a row that goes away lets go of the player', (tester) async {
      await mount(tester, phase: MediaPlaybackPhase.playing);
      final finger = await tester.startGesture(
        circle(tester).centerRight - const Offset(30, 0),
      );
      await run(tester, 600);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(chat.playback.intents.last, (name: 'scan', id: _id, value: null));
      await finger.up();
    });
  });

  testWidgets('in message selection every part is the message\'s, and it '
      'plays on', (tester) async {
    await mount(tester, phase: MediaPlaybackPhase.playing);
    chat.selection.startSelection(0);
    await tester.pump();
    await tester.tapAt(circle(tester).center);
    await run(tester, 100);
    expect(chat.intents, isEmpty);
    expect(circle(tester).width, 272);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the transcribe button beside it is hit out of the circle', (
    tester,
  ) async {
    await mount(tester, transcripts: {_id: const MediaTranscript()});
    final button = tester.getCenter(find.byType(MediaTranscriptGlyph));
    expect(circle(tester).contains(button), isFalse);
    expect(chat.partAt(button), MediaPart.transcriptButton);
    for (var tap = 0; tap < 4; tap++) {
      await chat.tap(tester, button);
      chat.later(const Duration(milliseconds: 60));
    }
    expect(chat.intents, ['openTranscript']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with its transcript open it is seeked as a voice message is', (
    tester,
  ) async {
    await mount(
      tester,
      phase: MediaPlaybackPhase.playing,
      transcripts: {
        _id: const MediaTranscript(text: MediaTranscriptText.heard('words')),
      },
    );
    final wave = tester.getRect(find.byType(MediaWaveformView));
    final finger = await tester.startGesture(wave.centerLeft);
    await finger.moveTo(wave.center);
    await finger.moveTo(wave.center + const Offset(2, 0));
    await finger.up();
    expect(seeks(), isNotEmpty);
    expect(chat.intents, isNot(contains('scan')));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a screen reader hears what it is and moves its place', (
    tester,
  ) async {
    await mount(tester, phase: MediaPlaybackPhase.paused);
    final node = find.semantics.byLabel(RegExp('^Video message'));
    expect(node, findsOne);
    tester.semantics.increase(node);
    expect(seeks().single, closeTo(.3, .001));
    chat.later();
    tester.semantics.tap(node);
    expect(chat.intents.last, 'toggle');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('P-45: the chat tells which items show, from the top down', (
    tester,
  ) async {
    await mount(tester, count: 6);
    final shown = chat.state.startCandidates().toList();
    expect(shown.length, inInclusiveRange(2, 6));
    expect(shown.map((it) => it.kind).toSet(), {MediaItemKind.round});
    expect(shown.any((it) => it.visible == 1), isTrue);
    expect(MediaVolumeStart.android.choose(shown), _id);
    await tester.pumpWidget(const SizedBox());
    expect(chat.state.startCandidates(), isEmpty);
  });
}
