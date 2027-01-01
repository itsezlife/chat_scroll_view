/// The words of a voice in a chat: asked for with its button, shown under it,
/// copied with the message.
///
/// **Seam:** the real chat screen over the composed dependencies, its
/// recogniser a fake the test answers for.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeClipRecogniser;

import '../../../support/heard_clips.dart';
import '../../../support/sound_screen_rig.dart';

void main() {
  Finder button(SoundScreenRig rig, int message) => find.descendant(
    of: rig.row(message),
    matching: find.byType(MediaTranscriptGlyph),
  );

  Finder words(SoundScreenRig rig, int message) => find.descendant(
    of: rig.row(message),
    matching: find.byType(ChatPlainTextBody),
  );

  String? textOf(WidgetTester tester, Finder body) => body.evaluate().isEmpty
      ? null
      : tester.widget<ChatPlainTextBody>(body).text;

  Future<void> openMenu(SoundScreenRig rig, int message) async {
    final rect = rig.tester.getRect(rig.row(message));
    await rig.tester.tapAt(rect.topRight + const Offset(-6, 6));
    await rig.settle();
  }

  // The guard against a burst of taps counts the real time.
  Future<void> pastGuard(WidgetTester tester) => tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 600)),
  );

  testWidgets('without a recogniser no voice has the button', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    expect(rig.row(58), findsOneWidget);
    expect(find.byType(MediaTranscriptGlyph), findsNothing);
    await rig.leave();
  });

  testWidgets('a tap asks once, and the words open under the voice', (
    tester,
  ) async {
    final speech = FakeClipRecogniser(holds: true);
    final rig = await SoundScreenRig.pump(tester, speech: speech);
    expect(button(rig, 58), findsOneWidget);
    expect(
      speech.listenings.length,
      0,
      reason: 'nothing leaves before the tap',
    );

    await tester.tap(button(rig, 58));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(button(rig, 58));
    await rig.settle();
    expect(speech.listenings.length, 1);

    await tester.runAsync(
      () => speech.last.tell(HeardClips.heard('Привет, Ада')),
    );
    await rig.settle();
    expect(textOf(tester, words(rig, 58)), 'Привет, Ада');
    expect(words(rig, 59), findsNothing);

    await pastGuard(tester);
    await tester.tap(button(rig, 58));
    await rig.settle();
    expect(words(rig, 58), findsNothing, reason: 'closed again');
    await rig.leave();
  });

  testWidgets('Copy takes the open words, and is not offered without them', (
    tester,
  ) async {
    final speech = FakeClipRecogniser(holds: true);
    final rig = await SoundScreenRig.pump(tester, speech: speech);
    final copy = find.text('Copy');
    await openMenu(rig, 58);
    expect(find.text('Reply'), findsOneWidget);
    expect(copy, findsNothing);
    await tester.binding.handlePopRoute();
    await rig.settle();

    await tester.tap(button(rig, 58));
    await rig.settle();
    await tester.runAsync(
      () => speech.last.tell(HeardClips.heard('2 * 2 * 2 _')),
    );
    await rig.settle();
    await openMenu(rig, 58);
    expect(copy, findsOneWidget);
    await tester.tap(copy);
    await rig.settle();

    final clipboard = rig.dependencies.clipboard as FakeRichClipboard;
    expect((await clipboard.read())?.plain, '2 * 2 * 2 _');
    await rig.leave();
  });

  testWidgets('a recording the service finds too long is said over the chat', (
    tester,
  ) async {
    final speech = FakeClipRecogniser(holds: true);
    final rig = await SoundScreenRig.pump(tester, speech: speech);
    await tester.tap(button(rig, 58));
    await rig.settle();
    await tester.runAsync(
      () => speech.last.tell(const ClipHearing.failed(SpeechFailure.tooLong())),
    );
    await rig.settle(4);
    expect(
      find.text('This recording is too long to transcribe.'),
      findsWidgets,
    );
    await rig.leave();
  });

  testWidgets(
    'on a desktop a failure stands where the words would',
    (tester) async {
      final speech = FakeClipRecogniser(holds: true);
      final rig = await SoundScreenRig.pump(tester, speech: speech);
      await tester.tap(button(rig, 58));
      await rig.settle();
      await tester.runAsync(
        () => speech.last.tell(
          const ClipHearing.failed(SpeechFailure.unreachable()),
        ),
      );
      await rig.settle();
      expect(textOf(tester, words(rig, 58)), 'Could not transcribe.');
      await rig.leave();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('the word being said is marked as the voice plays', (
    tester,
  ) async {
    final speech = FakeClipRecogniser(holds: true);
    final rig = await SoundScreenRig.pump(tester, speech: speech);
    await tester.tap(button(rig, 58));
    await rig.settle();
    await tester.runAsync(() => speech.last.tell(HeardClips.heard('one two')));
    await rig.settle();
    final tint = tester.widget<ChatPlainTextBody>(words(rig, 58)).underlay;
    expect(tint, isNotNull);
    var marked = 0;
    void count() => marked++;
    tint!.addListener(count);

    await pastGuard(tester);
    // The row is taller by its words: the control stays at its top.
    await tester.tapAt(
      tester.getRect(rig.row(58)).topLeft + const Offset(34, 50),
    );
    await rig.settle();
    expect(marked, greaterThan(0));

    marked = 0;
    rig.engines.live.single.advance(const Duration(milliseconds: 1500));
    await rig.settle();
    expect(marked, greaterThan(0), reason: 'the next word');
    tint.removeListener(count);
    rig.dependencies.playback.player.foremost.value?.close();
    await rig.leave();
  });
}
