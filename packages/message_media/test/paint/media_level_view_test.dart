/// P-51: the blobs behind a play control follow the sound, and read it only
/// while they can be seen.
///
/// **Seam:** `MediaLevelView` over `FakeMediaItemPlayback`; observed through
/// who listens to the level and the outlines drawn.
library;

import 'dart:ui' as ui;

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/src/paint/media_level_view.dart';
import 'package:message_media/testing.dart';

const _id = MediaItemId('a');
const _playing = MediaPlaybackState.active(MediaPlaybackPhase.playing);
const _paused = MediaPlaybackState.active(MediaPlaybackPhase.paused);
const _loud = MediaPlaybackLevel(1, bands: [1, 1, 1, 1, 1, 1]);

void main() {
  late FakeMediaItemPlayback playback;
  late ScrollController scroll;

  setUp(() {
    playback = FakeMediaItemPlayback(length: const Duration(seconds: 12));
    scroll = ScrollController();
    addTearDown(playback.dispose);
    addTearDown(scroll.dispose);
  });

  Future<void> show(
    WidgetTester tester, {
    MediaVoiceRowPolicy policy = MediaVoiceRowPolicy.android,
    bool ticks = true,
    bool still = false,
  }) => tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: TickerMode(
          enabled: ticks,
          child: MediaItemPlaybackScope(
            playback: playback,
            child: ListView(
              controller: scroll,
              children: [
                Center(
                  child: SizedBox.square(
                    dimension: 44,
                    child: MediaLevelView(
                      item: MediaItemFixtures.voice(id: 'a'),
                      state: playback.stateOf(_id),
                      level: policy.level,
                      look: policy.look.level!,
                      color: const Color(0xff3390ec),
                    ),
                  ),
                ),
                const SizedBox(height: 3000),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> play(WidgetTester tester) async {
    playback.put(_id, _playing);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
  }

  // How wide the widest blob is.
  double width(WidgetTester tester) {
    final canvas = TestRecordingCanvas();
    final box = tester.renderObject<RenderCustomPaint>(
      find.descendant(
        of: find.byType(MediaLevelView),
        matching: find.byType(CustomPaint),
      ),
    );
    box.painter!.paint(canvas, box.size);
    return [
      for (final call in canvas.invocations)
        if (call.invocation.memberName == #drawPath)
          (call.invocation.positionalArguments.first as ui.Path)
              .getBounds()
              .width,
    ].fold(0, (a, b) => a > b ? a : b);
  }

  testWidgets('it is listened to while it plays, and no longer', (
    tester,
  ) async {
    await show(tester);
    expect(playback.hearsLevel(_id), isFalse);
    await play(tester);
    expect(playback.hearsLevel(_id), isTrue);
    playback.put(_id, _paused);
    expect(playback.hearsLevel(_id), isFalse);
    playback.put(_id, _playing);
    await tester.pump();
    expect(playback.hearsLevel(_id), isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(playback.hearsLevel(_id), isFalse);
  });

  testWidgets('mounted but scrolled away it rests, and moves again in sight', (
    tester,
  ) async {
    await show(tester);
    await play(tester);
    scroll.jumpTo(120);
    await tester.pump();
    await tester.pump();
    expect(
      find.byType(MediaLevelView, skipOffstage: false),
      findsOneWidget,
      reason: 'the list keeps it',
    );
    expect(playback.hearsLevel(_id), isFalse);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'nothing moves');
    scroll.jumpTo(0);
    await tester.pump();
    await tester.pump();
    expect(playback.hearsLevel(_id), isTrue);
  });

  testWidgets('stopped out of sight, nothing is left of it in sight', (
    tester,
  ) async {
    for (final policy in [
      MediaVoiceRowPolicy.android,
      MediaVoiceRowPolicy.ios,
      MediaVoiceRowPolicy.desktop,
    ]) {
      await show(tester, policy: policy);
      await play(tester);
      playback.putLevel(_id, _loud);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(width(tester), greaterThan(0));
      scroll.jumpTo(120);
      await tester.pump();
      await tester.pump();
      playback.put(_id, _paused);
      scroll.jumpTo(0);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(width(tester), 0, reason: '${policy.level.source}');
      playback.putLevel(_id, null);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('under a page that covers it, it is not listened to', (
    tester,
  ) async {
    await show(tester);
    await play(tester);
    await show(tester, ticks: false);
    await tester.pump();
    expect(playback.hearsLevel(_id), isFalse);
    await show(tester);
    await tester.pump();
    expect(playback.hearsLevel(_id), isTrue);
  });

  testWidgets('with reduced motion it never is', (tester) async {
    await show(tester, still: true);
    await play(tester);
    expect(playback.hearsLevel(_id), isFalse);
  });

  testWidgets('the desktop follows the waveform and listens to nothing', (
    tester,
  ) async {
    await show(tester, policy: MediaVoiceRowPolicy.desktop);
    await play(tester);
    expect(playback.hearsLevel(_id), isFalse);
  });

  testWidgets('Android shows a level 130 ms after it was told', (tester) async {
    await show(tester);
    await play(tester);
    await tester.pump(const Duration(milliseconds: 400));
    playback.putLevel(_id, _loud);
    for (var at = 0; at < 128; at += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final before = width(tester);
    for (var at = 128; at < 400; at += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // At rest it breathes up to 54; a loud band takes it past 56.
    expect(before, lessThan(55));
    expect(width(tester), greaterThan(56));
  });

  testWidgets('a level told between two others is shown too', (tester) async {
    await show(tester);
    await play(tester);
    await tester.pump(const Duration(milliseconds: 400));
    // The player spaces them; what comes a little early is not dropped.
    playback.putLevel(_id, const MediaPlaybackLevel(0.41));
    await tester.pump(const Duration(milliseconds: 60));
    playback.putLevel(_id, _loud);
    for (var at = 0; at < 400; at += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(width(tester), greaterThan(56));
  });
}
