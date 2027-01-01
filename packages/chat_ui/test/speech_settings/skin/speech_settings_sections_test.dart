/// The stock look of the speech settings.
///
/// **Seam:** `SpeechSettingsSections` over a controller of fake models.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'speech_settings_rig.dart';

void main() {
  group('a row says how far its language is', () {
    SpeechModelsState having(SpeechModelStatus status, [int? update]) =>
        FakeSpeechModels.sample.copyWith(
          models: [
            for (final model in FakeSpeechModels.sample.models)
              model.copyWith(
                status: status,
                update: () =>
                    update == null ? null : SpeechModelUpdate(size: update),
              ),
          ],
        );
    SpeechDownload bytes(int received) =>
        SpeechDownload(received: received, total: 1000);

    for (final (status, update, words, button) in [
      (const SpeechModelStatus.absent(), null, '1000 B', 'Download'),
      (
        const SpeechModelStatus.absent(hasFailed: true),
        null,
        "Didn't download, 1000 B",
        'Try again',
      ),
      (SpeechModelStatus.downloading(bytes(0)), null, 'Waiting…', 'Pause'),
      (
        SpeechModelStatus.downloading(bytes(400)),
        null,
        '400 B of 1000 B',
        'Pause',
      ),
      (
        SpeechModelStatus.paused(bytes(400)),
        null,
        'Paused, 400 B of 1000 B',
        'Continue',
      ),
      (
        SpeechModelStatus.downloading(bytes(1000)),
        null,
        'Getting ready…',
        null,
      ),
      (const SpeechModelStatus.ready(), null, 'On this device', null),
      (
        const SpeechModelStatus.ready(),
        900,
        'Update available, 900 B',
        'Update',
      ),
    ]) {
      testWidgets(words, (tester) async {
        final semantics = tester.ensureSemantics();
        final rig = SpeechSettingsRig(tester, state: having(status, update));
        await rig.pump();
        expect(rig.inRow(english, 'English'), findsOneWidget);
        expect(rig.inRow(english, words), findsOneWidget);
        expect(
          find.descendant(
            of: rig.row(english),
            matching: find.bySemanticsLabel(
              RegExp(r'^(Download|Try again|Pause|Continue|Update)$'),
            ),
          ),
          button == null ? findsNothing : findsOneWidget,
        );
        if (button != null) {
          expect(
            find.descendant(
              of: rig.row(english),
              matching: find.bySemanticsLabel(button),
            ),
            findsOneWidget,
          );
        }
        semantics.dispose();
      });
    }
  });

  testWidgets('a tap on a language chooses it and fetches it', (tester) async {
    final rig = SpeechSettingsRig(tester);
    await rig.pump();
    await tester.tap(rig.inRow(english, 'English'));
    await tester.pump();
    expect(rig.chosen, [english]);
    expect(rig.inRow(english, 'Waiting…'), findsOneWidget);
    await tester.tap(find.text('Detect automatically'));
    await tester.pump();
    expect(rig.chosen, isEmpty);
  });

  testWidgets('a tap on the control does not choose', (tester) async {
    final rig = SpeechSettingsRig(tester);
    await rig.pump();
    for (var i = 0; i < 5; i++) {
      await tester.tap(rig.control(english));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(rig.chosen, isEmpty);
    expect(rig.inRow(english, 'Waiting…'), findsOneWidget);
  });

  group('deleting a language', () {
    testWidgets('names the ones that go with it, and waits for a yes', (
      tester,
    ) async {
      final rig = SpeechSettingsRig(tester)..fetchAll();
      await rig.pump();
      await rig.openMenu(english);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete English?'), findsOneWidget);
      expect(
        find.text(
          'One file serves several languages. These will be deleted too: '
          'German.',
        ),
        findsOneWidget,
      );
      expectChromeText(tester, within: find.byType(ChromeAlert));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(rig.inRow(english, 'On this device'), findsOneWidget);

      await rig.openMenu(english);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(rig.inRow(english, '1000 B'), findsOneWidget);
      expect(rig.inRow(german, '1000 B'), findsOneWidget);
      expect(rig.models.state.value.modelOf(uzbek)!.isReady, isTrue);
    });

    testWidgets('all: asked once however often it is tapped, and the page '
        'stays under a double yes', (tester) async {
      final rig = SpeechSettingsRig(tester)..fetchAll();
      await rig.pump();
      final button = tester.getCenter(find.text('Delete all languages'));
      for (var i = 0; i < 4; i++) {
        await tester.tapAt(button);
      }
      await tester.pumpAndSettle();
      expect(find.byType(ChromeAlert), findsOneWidget);
      expect(find.textContaining('English, German, '), findsOneWidget);
      final yes = tester.getCenter(find.text('Delete'));
      await tester.tapAt(yes);
      await tester.tapAt(yes);
      await tester.pumpAndSettle();
      expect(find.byType(ChromeAlert), findsNothing);
      expect(find.byType(SpeechSettingsSections), findsOneWidget);
      expect(rig.models.state.value.hasModels, isFalse);
      expect(find.text('Delete all languages'), findsNothing);
    });

    testWidgets('is not asked where the policy says so', (tester) async {
      final rig = SpeechSettingsRig(
        tester,
        policy: const SpeechSettingsPolicy(asksToDelete: false),
      )..fetchAll();
      await rig.pump();
      await tester.tap(find.text('Delete all languages'));
      await tester.pump();
      expect(rig.models.state.value.hasModels, isFalse);
    });
  });

  testWidgets('the ways to write a language are in its menu', (tester) async {
    final rig = SpeechSettingsRig(tester);
    await rig.pump();
    expect(rig.inRow(uzbek, '500 B · Latin'), findsOneWidget);
    await rig.openMenu(uzbek);
    expect(find.text('Write it as'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
    await tester.tap(find.text('Cyrillic'));
    await tester.pumpAndSettle();
    expect(rig.inRow(uzbek, '500 B · Cyrillic'), findsOneWidget);
    expect(rig.chosen, isEmpty);
  });

  testWidgets('a held press on the row opens its menu, and the row stays', (
    tester,
  ) async {
    final rig = SpeechSettingsRig(tester);
    await rig.pump();
    await tester.longPress(rig.inRow(uzbek, 'Uzbek'));
    await tester.pumpAndSettle();
    expect(find.text('Write it as'), findsOneWidget);
    expect(rig.inRow(uzbek, 'Uzbek'), findsOneWidget);
    expect(rig.chosen, isEmpty);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(rig.inRow(uzbek, 'Uzbek'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Write it as'), findsOneWidget);
    expect(rig.chosen, isEmpty);
  });

  testWidgets('live text is switched from its whole row', (tester) async {
    final rig = SpeechSettingsRig(tester);
    await rig.pump();
    await tester.tap(find.text('Text while recording'));
    await tester.pumpAndSettle();
    expect(rig.liveText.value, isFalse);
  });

  testWidgets('a server is a choice only where the host has one', (
    tester,
  ) async {
    await SpeechSettingsRig(tester).pump();
    expect(find.text('On the server'), findsNothing);
    final rig = SpeechSettingsRig(tester, hasServer: true);
    await rig.pump();
    expect(find.text('Speech stays on this device'), findsOneWidget);
    await tester.tap(find.text('On the server'));
    await tester.pumpAndSettle();
    expect(rig.route.value, TranscriptionRoutePolicy.serverThenDevice);
    // It no longer says that speech stays here.
    expect(find.text('Speech stays on this device'), findsNothing);
    expect(find.text('A server may hear recordings'), findsOneWidget);
  });

  group('without a list', () {
    for (final (listing, words) in [
      (SpeechModelsListing.looking, 'Looking for languages…'),
      (SpeechModelsListing.failed, "Couldn't load the list of languages"),
      (
        SpeechModelsListing.unavailable,
        'This device cannot turn speech into text.',
      ),
    ]) {
      testWidgets(listing.name, (tester) async {
        final rig = SpeechSettingsRig(
          tester,
          state: SpeechModelsState(listing: listing),
        );
        await rig.pump();
        expect(find.text(words), findsOneWidget);
        expect(find.text('Detect automatically'), findsNothing);
        final before = rig.models.refreshes;
        await tester.tap(find.text(words), warnIfMissed: false);
        expect(
          rig.models.refreshes - before,
          listing == SpeechModelsListing.failed ? 1 : 0,
        );
      });
    }
  });

  group('opened at a language', () {
    SpeechModelsState many() => FakeSpeechModels.sample.copyWith(
      languages: [
        for (var i = 0; i < 40; i++)
          SpeechModelLanguage(
            language: SpokenLanguage('x$i'),
            modelId: const SpeechModelId('shared'),
          ),
        const SpeechModelLanguage(
          language: uzbek,
          modelId: SpeechModelId('own'),
        ),
      ],
    );

    testWidgets('its row is brought in and lit, once', (tester) async {
      final rig = SpeechSettingsRig(tester, state: many());
      await rig.pump(openedAt: const SpokenLanguage('uz-Cyrl'));
      await tester.pumpAndSettle();
      final window = Offset.zero & const Size(360, 900);
      expect(window.contains(tester.getCenter(rig.row(uzbek))), isTrue);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 9000));
      await tester.pumpAndSettle();
      rig.models.download(uzbek);
      await tester.pump(const Duration(seconds: 1));
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels,
        0,
      );
    });

    testWidgets('also when the list comes later', (tester) async {
      final rig = SpeechSettingsRig(tester, state: const SpeechModelsState());
      await rig.pump(openedAt: uzbek);
      rig.models.shown = many();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 3));
      final window = Offset.zero & const Size(360, 900);
      expect(window.contains(tester.getCenter(rig.row(uzbek))), isTrue);
    });
  });

  testWidgets('every part is the host’s to replace, alone', (tester) async {
    final rig = SpeechSettingsRig(tester, hasServer: true)..fetchAll();
    Widget own(String name) => SizedBox(height: 20, child: Text('own $name'));
    final slots = <String, SpeechSettingsSlots>{
      'privacy': SpeechSettingsSlots(privacy: (_, _, _) => own('privacy')),
      'live text': SpeechSettingsSlots(liveText: (_, _, _) => own('live text')),
      'detection': SpeechSettingsSlots(
        detection: (_, _, _) => own('detection'),
      ),
      'language': SpeechSettingsSlots(
        language: (_, _, row, stock) =>
            row.language == english ? own('language') : stock,
      ),
      'mark': SpeechSettingsSlots(
        mark: (_, _, row, stock) =>
            row.language == english ? own('mark') : stock,
      ),
      'delete all': SpeechSettingsSlots(
        deleteAll: (_, _, _) => own('delete all'),
      ),
      'place': SpeechSettingsSlots(
        place: (_, _, place, stock) =>
            place == SpeechPlace.server ? own('place') : stock,
      ),
      'section': SpeechSettingsSlots(
        section: (_, _, {required rows, title, footer}) => Column(
          children: [if (title == 'Languages') own('section'), ...rows],
        ),
      ),
    };
    for (final MapEntry(key: name, value: slot) in slots.entries) {
      await rig.pump(slots: slot);
      expect(find.text('own $name'), findsOneWidget, reason: name);
      expect(rig.row(uzbek), findsOneWidget, reason: name);
    }
    rig.models
      ..deleteAll()
      ..download(english);
    await rig.pump(
      slots: SpeechSettingsSlots(
        control: (_, view, row, stock) => row.language == english
            ? GestureDetector(
                onTap: () => view.settings.act(row.language),
                child: own('control'),
              )
            : stock,
      ),
    );
    await tester.tap(find.text('own control'));
    await tester.pump();
    expect(rig.inRow(english, 'Paused, 0 B of 1000 B'), findsOneWidget);
  });

  testWidgets('a size and a colour of the host’s', (tester) async {
    final rig = SpeechSettingsRig(tester);
    await rig.pump(
      style: SpeechSettingsStyle(
        rowHeight: 90,
        colors: (palette) => SpeechSettingsColors.standard(
          palette,
        ).copyWith(text: const Color(0xFF00FF00)),
      ),
    );
    expect(tester.getSize(rig.row(english)).height, 90);
    final text = tester.widget<Text>(rig.inRow(english, 'English'));
    expect(text.style!.color, const Color(0xFF00FF00));
  });

  testWidgets('in Russian, right to left, in a narrow window with large text', (
    tester,
  ) async {
    final rig = SpeechSettingsRig(tester, hasServer: true)..fetchAll();
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await rig.pump(
      strings: ChromeStringsPresets.russian,
      direction: TextDirection.rtl,
      size: const Size(320, 700),
      palette: const ChromePalette.dark(),
    );
    expect(tester.takeException(), isNull);
    // The name stands at the start of its row, so in a capital letter.
    expect(rig.inRow(english, 'Английский'), findsOneWidget);
    expect(
      tester.getCenter(rig.inRow(english, 'Английский')).dx,
      greaterThan(
        tester.getCenter(find.byKey(SpeechLanguageTile.menuKeyOf(english))).dx,
      ),
    );
    expectChromeText(tester);
  });

  testWidgets('a chosen language is one to assistive technology, and its '
      'arrival is told', (tester) async {
    final semantics = tester.ensureSemantics();
    final rig = SpeechSettingsRig(tester);
    await rig.pump();
    await tester.tap(rig.inRow(english, 'English'));
    await tester.pump();
    expect(
      tester.getSemantics(rig.inRow(english, 'English')),
      isSemantics(
        label: 'English\nWaiting…',
        isButton: true,
        hasCheckedState: true,
        isChecked: true,
        hasTapAction: true,
      ),
    );
    rig.models.arrive();
    await tester.pump();
    expect(
      tester.takeAnnouncements().map((said) => said.message),
      containsAll(<String>['English is ready']),
    );
    semantics.dispose();
  });
}
