import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart';

import '../player_bar_rig.dart';
import 'player_bar_skin_rig.dart';

void main() {
  Finder part(PlayerBarPart part) => PlayerBarSkinRig.part(part);

  PlayerBarToggleGlyphState glyph(WidgetTester tester) =>
      tester.state(find.byType(PlayerBarToggleGlyph));

  group('play and pause', () {
    testWidgets('a press pauses, the glyph turns over 300 ms', (tester) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      expect(glyph(tester).pause, 1);
      await tester.tap(part(PlayerBarPart.toggle));
      await tester.pump();
      expect(rig.rig.shown.phase, PlayerBarPhase.paused);
      await tester.pump(const Duration(milliseconds: 150));
      expect(glyph(tester).pause, closeTo(0.5, 0.01));
      await tester.pump(const Duration(milliseconds: 150));
      expect(glyph(tester).pause, 0);
      expect(tester.getSemantics(part(PlayerBarPart.toggle)).label, 'Play');
    });

    testWidgets('a burst of presses ends where the last one leads', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      for (var tap = 0; tap < 5; tap++) {
        await tester.tap(part(PlayerBarPart.toggle));
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();
      expect(rig.rig.shown.phase, PlayerBarPhase.paused);
      expect(glyph(tester).pause, 0);
    });

    testWidgets('a bar that comes in turns its glyph from play', (
      tester,
    ) async {
      await PlayerBarSkinRig.pump(tester, enters: true);
      expect(glyph(tester).pause, 0);
      await tester.pump(const Duration(milliseconds: 150));
      expect(glyph(tester).pause, closeTo(0.5, 0.01));
      await tester.pump(const Duration(milliseconds: 200));
      expect(glyph(tester).pause, 1);
    });

    testWidgets('built again on every frame it turns in its time', (
      tester,
    ) async {
      await PlayerBarSkinRig.pump(tester);
      await tester.tap(part(PlayerBarPart.toggle));
      await tester.pump();
      for (var frame = 0; frame < 15; frame++) {
        glyph(tester).didUpdateWidget(glyph(tester).widget);
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(glyph(tester).pause, closeTo(0.5, 0.01));
    });

    testWidgets('it stands still where motion is off', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await PlayerBarSkinRig.pump(tester);
      await tester.tap(part(PlayerBarPart.toggle));
      await tester.pump();
      expect(glyph(tester).pause, 0);
    });
  });

  testWidgets('the close ends the voice, a burst of it only that', (
    tester,
  ) async {
    final rig = await PlayerBarSkinRig.pump(
      tester,
      item: PlayerBarRig.music('song'),
    );
    rig.rig.player.play(PlayerBarRig.voice('a'));
    await tester.pump();
    final close = tester.getCenter(part(PlayerBarPart.close));
    await tester.tapAt(close);
    await tester.tapAt(close);
    await tester.tapAt(close);
    await tester.pump();
    expect(rig.rig.shown.item.key.id, 'song');
  });

  testWidgets('the neighbours: a press goes there, a dim one nowhere', (
    tester,
  ) async {
    final songs = [PlayerBarRig.music('one'), PlayerBarRig.music('two')];
    final rig = await PlayerBarSkinRig.pump(
      tester,
      platform: SoundPlatform.web,
      item: songs.first,
      queue: PlaybackList(songs),
      width: 800,
    );
    final tokens = PlayerBarTokens.fromPalette(const ChromePalette.light());
    Color? colour(PlayerBarPart of) => tester
        .widget<ChromeIcon>(
          find.descendant(of: part(of), matching: find.byType(ChromeIcon)),
        )
        .color;
    expect(colour(PlayerBarPart.previous), tokens.iconOff);
    expect(colour(PlayerBarPart.next), tokens.icon);
    for (var tap = 0; tap < 3; tap++) {
      await tester.tap(part(PlayerBarPart.next));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(rig.rig.shown.item.key.id, 'two');
    expect(colour(PlayerBarPart.next), tokens.iconOff);
    await tester.tap(part(PlayerBarPart.previous));
    await tester.pumpAndSettle();
    expect(rig.rig.shown.item.key.id, 'one');
  });

  testWidgets('repeat: a press sets the next one, marked while on', (
    tester,
  ) async {
    final rig = await PlayerBarSkinRig.pump(
      tester,
      platform: SoundPlatform.desktop,
      item: PlayerBarRig.music('song'),
      width: 800,
    );
    final tokens = PlayerBarTokens.fromPalette(const ChromePalette.light());
    ChromeIcon icon() => tester.widget<ChromeIcon>(
      find.descendant(
        of: part(PlayerBarPart.repeat),
        matching: find.byType(ChromeIcon),
      ),
    );
    expect(icon().id, ChromeIconId.repeat);
    expect(icon().color, tokens.icon);
    await tester.tap(part(PlayerBarPart.repeat));
    await tester.pump();
    expect(rig.rig.shown.repeat, PlaybackRepeat.one);
    expect(icon().id, ChromeIconId.repeatOne);
    expect(icon().color, tokens.active);
    await tester.tap(part(PlayerBarPart.repeat));
    await tester.tap(part(PlayerBarPart.repeat));
    await tester.pump();
    expect(rig.rig.shown.repeat, PlaybackRepeat.off);
  });

  testWidgets('the web marks repeat with a plate', (tester) async {
    await PlayerBarSkinRig.pump(
      tester,
      platform: SoundPlatform.web,
      item: PlayerBarRig.music('song'),
      width: 800,
    );
    final tokens = PlayerBarTokens.fromPalette(const ChromePalette.light());
    Finder plate() => find.descendant(
      of: part(PlayerBarPart.repeat),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration ==
                BoxDecoration(color: tokens.plate, shape: BoxShape.circle),
      ),
    );
    expect(plate(), findsNothing);
    await tester.tap(part(PlayerBarPart.repeat));
    await tester.pump();
    expect(plate(), findsOneWidget);
  });

  group('a press on the text', () {
    testWidgets('leads to the item, a burst of it once', (tester) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      final text = tester.getCenter(PlayerBarSkinRig.text);
      for (var tap = 0; tap < 4; tap++) {
        await tester.tapAt(text);
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(rig.rig.opened, [
        PlayerBarDestination.item(PlayerBarRig.voice('a')),
      ]);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tapAt(text);
      expect(rig.rig.opened, hasLength(2));
    });

    testWidgets('leads nowhere where the policy has no way', (tester) async {
      final rig = await PlayerBarSkinRig.pump(
        tester,
        platform: SoundPlatform.desktop,
        item: PlayerBarRig.music('song'),
        width: 800,
      );
      await tester.tapAt(tester.getCenter(PlayerBarSkinRig.text));
      expect(rig.rig.opened, isEmpty);
    });

    testWidgets('a mouse that rests on the desktop song opens the player', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(
        tester,
        platform: SoundPlatform.desktop,
        item: PlayerBarRig.music('song'),
        width: 800,
      );
      await rig.hover(PlayerBarSkinRig.text);
      await tester.pump(const Duration(milliseconds: 301));
      expect(rig.rig.opened.single, isA<PlayerBarDestination$Player>());
    });
  });

  testWidgets('every control is a named button', (tester) async {
    final handle = tester.ensureSemantics();
    await PlayerBarSkinRig.pump(
      tester,
      platform: SoundPlatform.web,
      item: PlayerBarRig.music('song'),
      width: 800,
      strings: ChromeStringsPresets.russian,
    );
    for (final name in ['Пауза', 'Закрыть плеер']) {
      expect(find.bySemanticsLabel(name), findsOneWidget, reason: name);
    }
    handle.dispose();
  });
}
