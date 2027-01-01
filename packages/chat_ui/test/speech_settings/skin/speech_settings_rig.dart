/// The speech settings on a page of an app, for the tests of their look.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

const SpokenLanguage english = SpokenLanguage('en');
const SpokenLanguage german = SpokenLanguage('de');
const SpokenLanguage uzbek = SpokenLanguage('uz');

final class SpeechSettingsRig {
  SpeechSettingsRig(
    this.tester, {
    SpeechModelsState state = FakeSpeechModels.sample,
    SpeechSettingsPolicy policy = const SpeechSettingsPolicy(),
    bool hasServer = false,
    bool hasLiveText = true,
  }) : models = FakeSpeechModels(state: state) {
    settings = SpeechSettingsController(
      models: models,
      policy: policy,
      liveText: hasLiveText
          ? SpeechSwitchSetting(
              value: liveText,
              onChanged: (on) => liveText.value = on,
            )
          : null,
      place: hasServer
          ? SpeechPlaceSetting(
              value: route,
              onChanged: (next) => route.value = next,
            )
          : null,
      clock: () => now,
    );
    addTearDown(settings.dispose);
  }

  final WidgetTester tester;
  final FakeSpeechModels models;
  final ValueNotifier<bool> liveText = ValueNotifier(true);
  final ValueNotifier<TranscriptionRoutePolicy> route = ValueNotifier(
    TranscriptionRoutePolicy.device,
  );
  late final SpeechSettingsController settings;
  Duration now = Duration.zero;

  /// What is chosen now.
  List<SpokenLanguage> get chosen => models.state.value.chosen;

  /// Brings every model here.
  void fetchAll() => models
    ..download(english)
    ..download(uzbek)
    ..arrive();

  Future<void> pump({
    SpeechSettingsSlots slots = const SpeechSettingsSlots(),
    SpeechSettingsStyle style = const SpeechSettingsStyle(),
    SpeechModelOrigin origin = SpeechModelOrigin.publicRepository,
    SpeechPrivacyPointsOf? privacyPoints,
    SpokenLanguage? openedAt,
    Size size = const Size(360, 900),
    ChromePalette palette = const ChromePalette.light(),
    ChromeStrings? strings,
    TextDirection direction = TextDirection.ltr,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    Widget? home,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChromeStringsScope(
        strings: strings ?? ChromeStringsPresets.english,
        child: ChromeThemeScope.data(
          data: ChromeThemeData.fromPalette(palette),
          child: ChromeMotionScope(
            speed: speed,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              builder: (context, child) =>
                  Directionality(textDirection: direction, child: child!),
              home:
                  home ??
                  ChromeTextRoot(
                    child: ColoredBox(
                      color: palette.surfaceDim,
                      child: SingleChildScrollView(
                        child: SpeechSettingsSections(
                          settings: settings,
                          slots: slots,
                          style: style,
                          origin: origin,
                          privacyPoints: privacyPoints,
                          openedAt: openedAt,
                        ),
                      ),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Finder row(SpokenLanguage language) =>
      find.byKey(SpeechLanguageTile.keyOf(language));

  Finder inRow(SpokenLanguage language, String words) =>
      find.descendant(of: row(language), matching: find.text(words));

  Finder control(SpokenLanguage language) =>
      find.byKey(SpeechLanguageTile.controlKeyOf(language));

  Future<void> openMenu(SpokenLanguage language) async {
    await tester.tap(find.byKey(SpeechLanguageTile.menuKeyOf(language)));
    await tester.pumpAndSettle();
    // A press on the anchor right after the menu opened is the second of a
    // double tap and closes it; that is told by the real clock.
    await tester.runAsync(
      () => Future<void>.delayed(ChromeMenu.doubleTapWindow),
    );
  }
}
