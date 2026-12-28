/// What is painted of a position while an item plays: at every frame of the
/// screen it is where the player is then, whatever the screen's rate.
///
/// **Seam:** a waveform over `ChatItemPlayback` and the player bar's line, both
/// over `FakeSharedPlayer`; observed through what they paint.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_player/testing.dart';

import '../player/skin/player_bar_skin_rig.dart';
import 'playback_entries.dart';

void main() {
  const rates = {
    60: Duration(microseconds: 16667),
    90: Duration(microseconds: 11111),
    120: Duration(microseconds: 8333),
  };

  // Goes on for a second of frames, the player as far as the time is; what
  // [painted] gives at each, and what [expected] gives for its position.
  Future<void> expectEvery(
    WidgetTester tester,
    FakePlaybackSlot slot,
    Duration frame, {
    required double Function() painted,
    required double Function(Duration position) expected,
  }) async {
    // Not in step with what a timer would do.
    await tester.pump(const Duration(milliseconds: 5));
    for (var at = 0; at * frame.inMicroseconds < 1000000; at++) {
      slot.position += frame;
      await tester.pump(frame);
      expect(
        painted(),
        closeTo(expected(slot.position), 0.01),
        reason: 'frame $at',
      );
    }
  }

  for (final MapEntry(key: rate, value: frame) in rates.entries) {
    testWidgets('the waveform of a row that plays, at $rate frames a second', (
      tester,
    ) async {
      final player = FakeSharedPlayer();
      addTearDown(player.dispose);
      final entry = voiceEntry(1);
      final id = entry.item.id;
      final playback = ChatItemPlayback(
        player: player,
        owner: testChat,
        entryOf: (_) => entry,
      )..toggle(id);
      addTearDown(playback.dispose);
      const width = 200.0;
      const bars = MediaVoiceRowPolicy.android;
      await tester.pumpWidget(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            height: 20,
            child: MediaWaveformView(
              bars: bars.bars,
              waveform: Waveform.fromPeaks(List.filled(60, 20)),
              state: playback.stateOf(id),
              total: entry.item.descriptor.duration,
              played: const Color(0xff0000ff),
              rest: const Color(0xff888888),
            ),
          ),
        ),
      );
      final length = entry.item.descriptor.duration!;

      double boundary() {
        final box = tester.renderObject<RenderCustomPaint>(
          find.descendant(
            of: find.byType(MediaWaveformView),
            matching: find.byType(CustomPaint),
          ),
        );
        final canvas = TestRecordingCanvas();
        box.painter!.paint(canvas, box.size);
        final clips = [
          for (final call in canvas.invocations)
            if (call.invocation.memberName == #clipRect)
              call.invocation.positionalArguments.first as Rect,
        ];
        // The played part comes first.
        return clips.first.right;
      }

      await expectEvery(
        tester,
        player.voice,
        frame,
        painted: boundary,
        expected: (position) =>
            position.inMicroseconds /
            length.inMicroseconds *
            (width + bars.bars.cutOverrun),
      );
      await tester.pumpWidget(const SizedBox());
      // The frame it had asked for.
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse, reason: 'it rests');
    });

    testWidgets('the line of the player bar, at $rate frames a second', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(tester, pixelRatio: 3);
      final line = tester.state<PlayerBarProgressLineState>(
        find.byType(PlayerBarProgressLine),
      );
      await expectEvery(
        tester,
        rig.rig.player.voice,
        frame,
        painted: () => line.frame.rect.right,
        // It runs from 1 before the row to 1 after it, over ten seconds.
        expected: (position) => position.inMicroseconds / 1e7 * 372 - 1,
      );
    });
  }
}
