/// The phone at the ear and the volume keys in an open chat: what waits to be
/// heard plays, or a voice is recorded, while the chat is in front.
///
/// **Seam:** `ChatScreen` over the composed dependencies with a fake detector,
/// fake keys, fake engines and a fake recorder.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuCard;
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_capture/testing.dart' show FakeVoiceRecorder;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_cues/mpx_cues.dart' show SampleSource$Asset;
import 'package:mpx_player/mpx_player.dart';

import '../../../support/sound_screen_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final field = find.byKey(const ValueKey<String>('text'));

  Future<void> speaks(SoundScreenRig rig) async {
    await rig.dependencies.audio.settings.switches.value!.raiseToSpeak.set(
      true,
    );
    await rig.settle(2);
  }

  Future<void> raise(SoundScreenRig rig) async {
    rig.ear.raise();
    await rig.settle(10);
  }

  Future<void> lower(SoundScreenRig rig) async {
    rig.ear.lower();
    await rig.settle(10);
  }

  String? plays(SoundScreenRig rig) =>
      switch (rig.dependencies.playback.player.voice.state.value) {
        PlaybackSlotState$Loading(:final item) ||
        PlaybackSlotState$Playing(:final item) => item.key.id,
        _ => null,
      };

  Future<void> hearAll(SoundScreenRig rig) async {
    for (final message in [58, 59]) {
      await rig.press(message);
    }
    rig.dependencies.playback.bar.close();
    await rig.settle();
  }

  testWidgets('a raise plays the oldest unheard voice, and starts nothing '
      'until the user has it speak', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    await raise(rig);
    expect(plays(rig), isNull);
    await lower(rig);

    await speaks(rig);
    await raise(rig);
    expect(plays(rig), 'item:58.0');
    rig.dependencies.playback.bar.close();
    await rig.leave();
    expect(rig.ear.surfaces, isEmpty);
    expect(rig.volumeKeys.isHeard, isFalse);
  });

  testWidgets('with nothing to hear it records, and lowered the voice waits '
      'to be sent', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    await speaks(rig);
    await hearAll(rig);

    await raise(rig);
    expect(rig.session.phase.value, isA<RecordPhase$RecordingHeld>());
    rig.session.record(const Duration(seconds: 3));
    await lower(rig);
    expect(rig.session.phase.value, isA<RecordPhase$Preview>());
    expect(rig.own, isEmpty);
  });

  testWidgets('text in the input keeps it from starting', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    await speaks(rig);
    await hearAll(rig);
    await tester.tap(field);
    await rig.settle();
    tester.testTextInput.enterText('words');
    await rig.settle();
    await raise(rig);
    expect(rig.session.phase.value, isA<RecordPhase$Idle>());
    await lower(rig);

    tester.testTextInput.enterText('');
    await rig.settle();
    await raise(rig);
    expect(rig.session.phase.value, isA<RecordPhase$RecordingHeld>());
    await lower(rig);
  });

  testWidgets('the menu of a message keeps it from starting', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    await speaks(rig);
    // The one above the voices.
    final words = tester.getRect(find.byType(MessageBubble).at(4));
    await tester.tapAt(words.centerLeft + const Offset(80, 0));
    await rig.settle();
    expect(find.byType(ChatMessageMenuCard), findsOneWidget);
    await raise(rig);
    expect(plays(rig), isNull);
    await rig.leave();
  });

  testWidgets('the menu of the header keeps it from starting', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    await speaks(rig);
    await tester.tap(find.byKey(ChatHeader.menuKey));
    await rig.settle();
    expect(rig.ear.surfaces, hasLength(1), reason: 'it is no page');
    await raise(rig);
    expect(plays(rig), isNull);
    await rig.leave();
  });

  testWidgets('a page over the chat takes the ear and the keys from it, and '
      'gives them back', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    final navigator = Navigator.of(tester.element(find.byType(ChatScreen)));
    navigator
        .push(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => const SizedBox.expand(),
          ),
        )
        .ignore();
    await rig.settle();
    expect(rig.ear.surfaces, isEmpty);
    expect(rig.volumeKeys.isHeard, isFalse);
    navigator.pop();
    await rig.settle();
    expect(rig.ear.surfaces, hasLength(1));
    expect(rig.volumeKeys.isHeard, isTrue);
  });

  testWidgets('iOS: the tone of a raised start sounds before the microphone '
      'opens', (tester) async {
    final voice = FakeVoiceRecorder();
    final rig = await SoundScreenRig.pump(
      tester,
      platform: SoundPlatform.ios,
      voice: voice,
    );
    await hearAll(rig);
    rig.samples.voices.clear();
    rig.ear.raise();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(
      [
        for (final it in rig.samples.voices)
          (it.source as SampleSource$Asset).key.split('/').last,
      ],
      [startsWith('record')],
    );
    await rig.settle(10);
    expect(voice.recordings, hasLength(1));
    await lower(rig);
  });

  testWidgets('a volume key starts the round video on screen, once', (
    tester,
  ) async {
    final rig = await SoundScreenRig.pump(tester, endsInRound: true);
    expect(rig.volumeKeys.press(), isTrue);
    await rig.settle();
    expect(plays(rig), 'item:59.0');
    for (var i = 0; i < 5; i++) {
      expect(rig.volumeKeys.press(), isFalse, reason: 'it is the volume');
    }
    rig.dependencies.playback.bar.close();
    await rig.leave();
    expect(rig.volumeKeys.isHeard, isFalse);
  });

  testWidgets('a voice on screen leaves a volume key alone', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    expect(rig.volumeKeys.isHeard, isTrue);
    expect(rig.volumeKeys.press(), isFalse);
    await rig.settle();
    expect(plays(rig), isNull);
  });
}
