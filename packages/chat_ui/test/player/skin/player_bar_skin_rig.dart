/// A page with nothing but the player bar's row on it, for the skin's tests.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' hide RichText;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart';

import '../player_bar_rig.dart';

/// The row of [style] over [rig], as wide as a phone's chat leaves it.
final class PlayerBarSkinRig {
  PlayerBarSkinRig._(this.tester, this.rig, this.setStyle);

  static Future<PlayerBarSkinRig> pump(
    WidgetTester tester, {
    SoundPlatform platform = SoundPlatform.android,
    PlayerBarStyle? style,
    PlayerBarPolicy? policy,
    PlaybackItem? item,
    PlaybackQueue? queue,
    PlayerBarFacts? facts,
    PlayerBarSlots slots = const PlayerBarSlots(),
    ChromeThemeData? theme,
    ChromeStrings? strings,
    TextDirection direction = TextDirection.ltr,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    bool enters = false,
    double width = 370,
    double pixelRatio = 1,
    TextScaler textScaler = TextScaler.noScaling,
  }) async {
    tester.view
      ..physicalSize = Size(width, 600) * pixelRatio
      ..devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);
    final rig = PlayerBarRig(policy: policy ?? PlayerBarPolicy.of(platform));
    addTearDown(rig.bar.dispose);
    final shown = item ?? PlayerBarRig.voice('a');
    rig.facts[shown.key] = FactsNotifier(
      facts ??
          PlayerBarFacts(sender: 'Ada', sentAt: DateTime(2026, 1, 1, 13, 32)),
    );
    rig.player.play(shown, queue: queue);
    final look = ValueNotifier(style ?? PlayerBarStyle.of(platform));
    addTearDown(look.dispose);
    final data =
        theme ?? ChromeThemeData.fromPalette(const ChromePalette.light());
    await tester.pumpWidget(
      ChromeStringsScope(
        strings: strings ?? ChromeStringsPresets.english,
        child: ChromeThemeScope.data(
          data: data,
          child: ChromeMotionScope(
            speed: speed,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              home: Builder(
                builder: (context) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: textScaler,
                    alwaysUse24HourFormat: true,
                  ),
                  child: Directionality(
                    textDirection: direction,
                    child: ChromeTextRoot(
                      child: ColoredBox(
                        color: data.palette.surface,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ValueListenableBuilder(
                            valueListenable: look,
                            builder: (context, style, _) => PlayerBarRow(
                              bar: rig.bar,
                              style: style,
                              slots: slots,
                              enters: enters,
                              now: () => DateTime(2026, 1, 1, 20),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return PlayerBarSkinRig._(tester, rig, (style) => look.value = style);
  }

  /// What is known of a song.
  static PlayerBarFacts track(String performer, String title) => PlayerBarFacts(
    item: MediaItem(
      id: MediaItemId(title),
      descriptor: ContentDescriptor(
        key: ContentKey.document(title),
        mimeType: 'audio/mpeg',
      ),
      audio: AudioDetails.track(title: title, performer: performer),
    ),
  );

  final WidgetTester tester;
  final PlayerBarRig rig;

  /// Changes the row's style.
  final ValueChanged<PlayerBarStyle> setStyle;

  PlayerBarController get bar => rig.bar;

  /// Brings a mouse over the middle of [finder].
  Future<TestGesture> hover(Finder finder) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(1, 500));
    await mouse.moveTo(tester.getCenter(finder));
    await tester.pump();
    return mouse;
  }

  static Finder part(PlayerBarPart part) => find.byKey(ValueKey(part));

  static Finder get text => find.byKey(PlayerBarRow.textKey);

  static Finder get line => find.byKey(PlayerBarRow.lineKey);

  /// The words of the row, the lines first.
  List<String> get words => [
    for (final text in tester.widgetList<RichText>(
      find.descendant(
        of: find.byType(PlayerBarRow),
        matching: find.byType(RichText),
      ),
    ))
      text.text.toPlainText(),
  ];

  /// The runs of the line that says [words].
  List<TextSpan> runsOf(String words) {
    final runs = <TextSpan>[];
    tester
        .widgetList<RichText>(find.byType(RichText))
        .firstWhere((text) => text.text.toPlainText() == words)
        .text
        .visitChildren((span) {
          if (span case TextSpan(text: _?)) runs.add(span);
          return true;
        });
    return runs;
  }

  /// Where a part is in the row.
  Rect rectOf(Finder finder) {
    final row = tester.getRect(find.byType(PlayerBarRow));
    return tester.getRect(finder).shift(-row.topLeft);
  }
}
