/// The page of speech turned into text, from a message whose model is missing
/// and from the settings.
///
/// **Seam:** the real chat screen over the composed dependencies, its models
/// and its recogniser fakes.
library;

import 'package:chat_scroll_view_example/src/feature/speech/widget/speech_settings_link.dart';
import 'package:chat_scroll_view_example/src/feature/speech/widget/speech_settings_page.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeClipRecogniser;

import '../../../support/sound_screen_rig.dart';

void main() {
  testWidgets('a voice whose model is missing opens the page, once for a burst '
      'of taps, and again after it', (tester) async {
    final recogniser = FakeClipRecogniser(holds: true);
    final rig = await SoundScreenRig.pump(tester, speech: recogniser);
    final button = find.descendant(
      of: rig.row(58),
      matching: find.byType(MediaTranscriptGlyph),
    );
    final at = tester.getCenter(button);
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 10));
    }
    await rig.settle();
    expect(recogniser.listenings, hasLength(1));
    await tester.runAsync(
      () => recogniser.last.tell(
        const ClipHearing.failed(
          SpeechFailure.noModel(language: SpokenLanguage('en')),
        ),
      ),
    );
    await rig.settle();
    expect(find.byType(SpeechSettingsPage), findsOneWidget);
    expect(
      tester
          .widget<SpeechSettingsPage>(find.byType(SpeechSettingsPage))
          .language,
      const SpokenLanguage('en'),
    );
    expectChromeText(tester, within: find.byType(SpeechSettingsPage));

    await tester.tap(find.byKey(SpeechSettingsPage.backKey));
    await rig.settle();
    expect(find.byType(SpeechSettingsPage), findsNothing);

    // The button's guard against a burst counts the real time.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    recogniser.refusal = const SpeechFailure.noModel(
      language: SpokenLanguage('en'),
    );
    await tester.tap(button);
    await rig.settle();
    expect(find.byType(SpeechSettingsPage), findsOneWidget);
    await tester.tap(find.byKey(SpeechSettingsPage.backKey));
    await rig.settle();
    await rig.leave();
  });

  testWidgets('the settings have a row of it', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    final context = tester.element(rig.row(58));
    final speech = rig.dependencies.speech;
    Navigator.of(context)
        .push(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => ChromeTextRoot(
              child: ListView(children: [SpeechSettingsLink(speech: speech)]),
            ),
          ),
        )
        .ignore();
    await rig.settle();
    final row = find.byKey(SpeechSettingsLink.rowKey);
    await tester.tap(row);
    await tester.tap(row, warnIfMissed: false);
    await rig.settle();
    expect(find.byType(SpeechSettingsPage), findsOneWidget);
    await tester.tap(find.byKey(SpeechSettingsPage.backKey));
    await rig.settle();
    expect(row.hitTestable(), findsOneWidget, reason: 'one page was opened');
    Navigator.of(tester.element(row)).pop();
    await rig.settle();
    await rig.leave();
  });
}
