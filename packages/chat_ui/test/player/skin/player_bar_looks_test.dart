/// The player bar's row by its looks: a golden per platform, and that a host
/// replaces every part of it.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_baseline/golden_baseline.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

import '../player_bar_rig.dart';
import 'player_bar_skin_rig.dart';

void main() {
  useGoldenBaselines('test/player/skin/player_bar_looks_test.dart');

  for (final platform in SoundPlatform.values) {
    testWidgets('looks: ${platform.name}', (tester) async {
      final isWide =
          platform == SoundPlatform.desktop || platform == SoundPlatform.web;
      final rig = await PlayerBarSkinRig.pump(
        tester,
        platform: platform,
        item: isWide ? PlayerBarRig.music('song') : null,
        facts: isWide ? PlayerBarSkinRig.track('Ada', 'A song') : null,
        width: isWide ? 700 : 370,
        pixelRatio: 2,
      );
      final slot = isWide ? rig.rig.player.music : rig.rig.player.voice;
      slot.position = rig.rig.shown.duration! * 0.4;
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expectChromeText(tester);
      await expectLater(
        find.byType(PlayerBarRow),
        matchesGoldenFile('goldens/player_bar_${platform.name}.png'),
      );
    });
  }

  group('a host replaces', () {
    testWidgets('the sizes', (tester) async {
      const android = PlayerBarStyle.android;
      final rig = await PlayerBarSkinRig.pump(
        tester,
        width: 700,
        style: android
            .copyWith(
              extent: 50,
              text: android.text.copyWith(titleSize: 20),
              speed: android.speed.copyWith(height: 20),
            )
            .withPart(android.leading.single.copyWith(width: 60)),
      );
      expect(tester.getSize(find.byType(PlayerBarRow)).height, 50);
      expect(
        tester.getSize(PlayerBarSkinRig.part(PlayerBarPart.toggle)).width,
        60,
      );
      expect(rig.runsOf('Ada at 13:32').first.style?.fontSize, 20);
      expect(
        tester.getSize(find.byKey(PlayerBarSpeedButton.outlineKey)).height,
        20,
      );
    });

    testWidgets('the order of the parts', (tester) async {
      const android = PlayerBarStyle.android;
      final rig = await PlayerBarSkinRig.pump(
        tester,
        style: android.copyWith(
          leading: android.trailing,
          trailing: android.leading,
        ),
      );
      expect(
        rig.rectOf(PlayerBarSkinRig.part(PlayerBarPart.close)).left,
        lessThan(50),
      );
      expect(
        rig.rectOf(PlayerBarSkinRig.part(PlayerBarPart.toggle)).left,
        greaterThan(300),
      );
    });

    testWidgets('the colours', (tester) async {
      const pink = Color(0xFFFF00AA);
      final theme = ChromeThemeData.fromPalette(const ChromePalette.light());
      final rig = await PlayerBarSkinRig.pump(
        tester,
        theme: theme.copyWith(
          playerBar: theme.playerBar.copyWith(
            strong: pink,
            icon: pink,
            toggle: pink,
          ),
        ),
      );
      expect(rig.runsOf('Ada at 13:32').first.style?.color, pink);
      expect(tester.widget<ChromeIcon>(find.byType(ChromeIcon)).color, pink);
      expect(
        tester
            .widget<PlayerBarToggleGlyph>(find.byType(PlayerBarToggleGlyph))
            .color,
        pink,
      );
    });

    testWidgets('the motion', (tester) async {
      const android = PlayerBarStyle.android;
      await PlayerBarSkinRig.pump(
        tester,
        style: android.copyWith(
          toggle: android.toggle.copyWith(
            morph: android.toggle.morph.copyWith(
              duration: const Duration(milliseconds: 100),
            ),
          ),
        ),
      );
      await tester.tap(PlayerBarSkinRig.part(PlayerBarPart.toggle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final glyph = tester.state<PlayerBarToggleGlyphState>(
        find.byType(PlayerBarToggleGlyph),
      );
      expect(glyph.pause, 0);
    });

    testWidgets('all of it goes at once where motion is off', (tester) async {
      await PlayerBarSkinRig.pump(tester, speed: ChromeMotionSpeed.instant);
      await tester.tap(PlayerBarSkinRig.part(PlayerBarPart.toggle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      final glyph = tester.state<PlayerBarToggleGlyphState>(
        find.byType(PlayerBarToggleGlyph),
      );
      expect(glyph.pause, 0);
    });

    testWidgets('each part, the text and the line', (tester) async {
      Widget mine(String name, Widget stock) => Stack(
        fit: StackFit.passthrough,
        children: [
          stock,
          SizedBox.shrink(key: ValueKey(name)),
        ],
      );
      final rig = await PlayerBarSkinRig.pump(
        tester,
        slots: PlayerBarSlots(
          parts: {
            for (final part in PlayerBarPart.values)
              part: (_, view, stock) => mine(part.name, stock),
          },
          text: (_, view, stock) => Text('mine: ${view.shown.item.key.id}'),
          line: (_, view, stock) => mine('line', stock),
        ),
      );
      for (final name in ['toggle', 'speed', 'close', 'line']) {
        expect(find.byKey(ValueKey(name)), findsOneWidget, reason: name);
      }
      expect(rig.words, contains('mine: a'));
      await tester.tap(PlayerBarSkinRig.part(PlayerBarPart.toggle));
      expect(rig.rig.shown.phase, PlayerBarPhase.paused);
    });

    testWidgets('the hint', (tester) async {
      await PlayerBarSkinRig.pump(
        tester,
        slots: PlayerBarSlots(hint: (_, view, stock) => const Text('hold me')),
      );
      await tester.tap(PlayerBarSkinRig.part(PlayerBarPart.speed));
      await tester.pumpAndSettle();
      expect(find.text('hold me'), findsOneWidget);
    });

    testWidgets('the words', (tester) async {
      final handle = tester.ensureSemantics();
      final rig = await PlayerBarSkinRig.pump(
        tester,
        strings: ChromeStringsPresets.russian,
        platform: SoundPlatform.ios,
      );
      expect(rig.words, contains('Голосовое сообщение'));
      expect(find.bySemanticsLabel('Закрыть плеер'), findsOneWidget);
      handle.dispose();
    });
  });

  testWidgets('large text grows no further than the row has room for', (
    tester,
  ) async {
    for (final platform in SoundPlatform.values) {
      final rig = await PlayerBarSkinRig.pump(
        tester,
        platform: platform,
        width: 700,
        textScaler: const TextScaler.linear(3),
      );
      expect(tester.takeException(), isNull);
      final text = rig.rectOf(PlayerBarSkinRig.text);
      expect(text.top, greaterThanOrEqualTo(-1), reason: platform.name);
      expect(
        text.bottom,
        lessThanOrEqualTo(PlayerBarStyle.of(platform).extent + 1),
        reason: platform.name,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });
}
