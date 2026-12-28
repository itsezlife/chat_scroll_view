/// A position moved while the item is paused: the row, the player's bar and
/// the counters show it at once, not when it plays again.
///
/// **Seam:** `ChatScreen` over the composed dependencies with fake engines.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_player/mpx_player.dart';

import '../../../support/sound_screen_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  double line(WidgetTester tester) {
    final state = tester.state<PlayerBarProgressLineState>(
      find.byType(PlayerBarProgressLine),
    );
    return state.frame.rect.width / state.context.size!.width;
  }

  double share(SoundScreenRig rig) {
    final voice = rig.dependencies.playback.player.voice;
    final state = voice.state.value as PlaybackSlotState$Holding;
    return voice.position.inMicroseconds /
        (state.duration ?? state.item.duration)!.inMicroseconds;
  }

  // The bar's own button: the row takes a second press in a row for a burst.
  Future<void> pause(WidgetTester tester, SoundScreenRig rig) async {
    await tester.tap(find.byKey(const ValueKey(PlayerBarPart.toggle)));
    await rig.settle();
  }

  testWidgets('a round video held at its side', (tester) async {
    final rig = await SoundScreenRig.pump(tester, endsInRound: true);
    final voice = rig.dependencies.playback.player.voice;
    final circle = tester.getRect(
      find.descendant(
        of: rig.row(59),
        matching: find.byKey(const ValueKey('round-loop')),
      ),
    );
    String clock() => tester
        .widgetList<RichText>(
          find.descendant(
            of: find.descendant(
              of: rig.row(59),
              matching: find.byType(MediaRoundClock),
            ),
            matching: find.byType(RichText),
          ),
        )
        .map((text) => text.text.toPlainText())
        .join();

    await tester.tapAt(circle.center);
    await rig.settle();
    await pause(tester, rig);
    expect(voice.state.value, isA<PlaybackSlotState$Paused>());
    final (was, wasClock) = (line(tester), clock());

    final finger = await tester.startGesture(
      circle.centerRight - Offset(circle.width * .23, 0),
    );
    await rig.settle(40);
    expect(clock(), isNot(wasClock));
    await finger.up();
    await rig.settle(4);
    expect(voice.state.value, isA<PlaybackSlotState$Paused>());
    expect(share(rig), greaterThan(.05));
    expect(line(tester), greaterThan(was));
    expect(line(tester), closeTo(share(rig), .02));
    await rig.leave();
  });

  testWidgets('a voice message by its waveform', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    final voice = rig.dependencies.playback.player.voice;
    await rig.press(59);
    await pause(tester, rig);
    expect(voice.state.value, isA<PlaybackSlotState$Paused>());
    final wave = tester.getRect(
      find.descendant(
        of: rig.row(59),
        matching: find.byType(MediaWaveformView),
      ),
    );
    final finger = await tester.startGesture(wave.centerLeft);
    for (var i = 1; i <= 5; i++) {
      await finger.moveTo(wave.centerLeft + Offset(wave.width * .12 * i, 0));
      await rig.settle(3);
    }
    await finger.up();
    await rig.settle(4);
    expect(share(rig), greaterThan(.4));
    expect(line(tester), closeTo(share(rig), .02));
    await rig.leave();
  });
}
