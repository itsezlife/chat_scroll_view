import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart';

import '../full_player_rig.dart';
import 'full_player_skin_rig.dart';

void main() {
  Future<FullPlayerSkinRig> android(
    WidgetTester tester, {
    FullPlayerRig? rig,
  }) => FullPlayerSkinRig.pumpControls(tester, rig: rig);

  Future<FullPlayerSkinRig> ios(WidgetTester tester) =>
      FullPlayerSkinRig.pumpControls(
        tester,
        rig: FullPlayerRig(policy: FullPlayerPolicy.ios),
        style: FullPlayerStyle.ios,
        size: const Size(390, 800),
      );

  Finder part(FullPlayerPart of) => FullPlayerSkinRig.part(of);

  testWidgets('the parts stand where the frame has them', (tester) async {
    final rig = await android(tester);
    expect(
      rig.rectOf(FullPlayerPart.line),
      const Rect.fromLTRB(5, 67, 355, 111),
    );
    expect(
      rig.rectOf(FullPlayerPart.toggle),
      const Rect.fromLTWH(156, 120, 48, 48),
    );
    expect(part(FullPlayerPart.cover), findsNothing);
  });

  testWidgets('it says the track and who performs it', (tester) async {
    final rig = await android(tester);
    expect(rig.wordsIn(part(FullPlayerPart.title)), ['Song 2']);
    expect(rig.wordsIn(part(FullPlayerPart.second)), ['Larks']);
  });

  testWidgets('the times run', (tester) async {
    final rig = await android(tester);
    rig.rig.player.music.position = const Duration(seconds: 65);
    await tester.pump(const Duration(milliseconds: 300));
    expect(rig.wordsIn(part(FullPlayerPart.elapsed)), ['1:05']);
    expect(rig.wordsIn(part(FullPlayerPart.total)), ['20:00']);
  });

  testWidgets('a paused one follows a position that is moved elsewhere', (
    tester,
  ) async {
    final rig = await android(tester);
    rig.rig.full.toggle();
    await tester.pumpAndSettle();
    rig.rig.player.music.seekTo(const Duration(minutes: 10));
    await tester.pump();
    expect(rig.wordsIn(part(FullPlayerPart.elapsed)), ['10:00']);
    final line = tester.state<FullPlayerLineState>(find.byType(FullPlayerLine));
    expect(line.frame.played.right, closeTo(line.frame.track.center.dx, 1));
  });

  testWidgets('iOS: the second time counts down', (tester) async {
    final rig = await ios(tester);
    rig.rig.player.music.position = const Duration(seconds: 65);
    await tester.pump(const Duration(milliseconds: 300));
    expect(rig.wordsIn(part(FullPlayerPart.total)), ['-18:55']);
  });

  testWidgets('a press on play pauses, a burst answers each', (tester) async {
    final rig = await android(tester);
    await tester.tap(part(FullPlayerPart.toggle));
    await tester.pump();
    expect(rig.rig.shown.phase, PlayerBarPhase.paused);
    for (var i = 0; i < 5; i++) {
      await tester.tap(part(FullPlayerPart.toggle));
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(rig.rig.shown.phase, PlayerBarPhase.playing);
    await tester.pumpAndSettle();
  });

  testWidgets('a press on next goes on, held it scans and does not', (
    tester,
  ) async {
    final rig = await android(tester);
    await tester.tap(part(FullPlayerPart.next));
    await tester.pump();
    expect(rig.rig.shown.item.key.id, '1');

    final hold = await tester.startGesture(
      tester.getCenter(part(FullPlayerPart.next)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(rig.full.isScanning, isTrue);
    await hold.up();
    await tester.pump();
    expect(rig.full.isScanning, isFalse);
    expect(rig.rig.shown.item.key.id, '1');
  });

  testWidgets('a burst on a step button goes one track each, to the end', (
    tester,
  ) async {
    final rig = await android(tester);
    for (var i = 0; i < 5; i++) {
      await tester.tap(part(FullPlayerPart.next));
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(rig.rig.shown.item.key.id, '0');
    await tester.tap(part(FullPlayerPart.previous));
    await tester.pump(const Duration(milliseconds: 10));
    await tester.tap(part(FullPlayerPart.previous));
    await tester.pump(const Duration(milliseconds: 10));
    expect(rig.rig.shown.item.key.id, '2');
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  });

  testWidgets('a finger that leaves a step button does not step', (
    tester,
  ) async {
    final rig = await android(tester);
    final press = await tester.startGesture(
      tester.getCenter(part(FullPlayerPart.previous)),
    );
    await press.moveBy(const Offset(0, 40));
    await press.moveBy(const Offset(0, -40));
    await press.up();
    await tester.pump(const Duration(seconds: 1));
    expect(rig.rig.shown.item.key.id, '2');
  });

  testWidgets('a step by a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    final rig = await android(tester);
    tester.semantics.tap(find.semantics.byLabel('Next'));
    await tester.pump();
    expect(rig.rig.shown.item.key.id, '1');
    semantics.dispose();
  });

  testWidgets('a drag along the line moves the track as it is let go', (
    tester,
  ) async {
    final rig = await android(tester);
    final box = tester.getRect(part(FullPlayerPart.line));
    final drag = await tester.startGesture(
      box.centerLeft + const Offset(16, 0),
    );
    await drag.moveTo(box.center);
    await tester.pump();
    expect(rig.rig.shown.seekPosition, const Duration(minutes: 10));
    expect(rig.wordsIn(part(FullPlayerPart.elapsed)), ['10:00']);
    await drag.up();
    await tester.pump();
    expect(rig.rig.shown.seekPosition, isNull);
    expect(rig.rig.player.music.position, const Duration(minutes: 10));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  });

  testWidgets('one button has repeat and order, one menu at a burst', (
    tester,
  ) async {
    final rig = await android(tester);
    for (var i = 0; i < 4; i++) {
      await tester.tap(part(FullPlayerPart.modes), warnIfMissed: false);
    }
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Shuffle'), findsOneWidget);
    expect(find.text('Repeat: one'), findsOneWidget);
    // Choosing the active one turns it off, so there is no row for that.
    expect(find.text('Repeat: off'), findsNothing);
    await tester.tap(find.text('Shuffle'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(rig.rig.shown.order, PlaybackOrder.shuffled);
    expect(find.text('Shuffle'), findsNothing);
  });

  testWidgets('its menu lies over the button, the groups close together', (
    tester,
  ) async {
    await android(tester);
    final button = tester.getRect(part(FullPlayerPart.modes));
    await tester.tap(part(FullPlayerPart.modes));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    final menu = _menuRect(tester);
    expect(menu.left, button.left + 4);
    expect(menu.bottom, button.bottom + 3);
    // Four rows and two gaps.
    expect(menu.height, 4 * 48 + 2 * 4);
  });

  testWidgets('the menu of the actions stands over its button', (tester) async {
    await android(tester);
    final button = tester.getRect(part(FullPlayerPart.actions));
    await tester.tap(part(FullPlayerPart.actions));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    final menu = _menuRect(tester);
    expect(menu.right, button.right - 4);
    expect(menu.bottom, button.top - 8);
  });

  testWidgets('the glyphs to the next and the previous are full', (
    tester,
  ) async {
    final rig = await android(tester);
    expect(find.byType(FullPlayerStepGlyph), findsNWidgets(2));
    expect(
      tester.getSize(find.byType(PlayerBarToggleGlyph)),
      const Size(64, 64),
    );
    const style = FullPlayerStyle.android;
    rig.style.value = style.copyWith(
      controls: style.controls.copyWith(
        transport: style.controls.transport.copyWith(hasFullSteps: false),
      ),
    );
    await tester.pump();
    expect(find.byType(FullPlayerStepGlyph), findsNothing);
  });

  testWidgets('iOS: a button each, that goes through them', (tester) async {
    final rig = await ios(tester);
    await tester.tap(part(FullPlayerPart.order));
    await tester.pump();
    expect(rig.rig.shown.order, PlaybackOrder.reversed);
    await tester.tap(part(FullPlayerPart.repeat));
    await tester.pump();
    expect(rig.rig.shown.repeat, PlaybackRepeat.one);
  });

  testWidgets('iOS: a burst ends where the last press leads', (tester) async {
    final rig = await ios(tester);
    final modes = rig.rig.policy.queue;
    for (var i = 0; i < modes.orders.length + 1; i++) {
      await tester.tap(part(FullPlayerPart.order));
    }
    for (var i = 0; i < modes.repeats.length + 1; i++) {
      await tester.tap(part(FullPlayerPart.repeat));
    }
    await tester.pump();
    expect(rig.rig.shown.order, modes.orders[1]);
    expect(rig.rig.shown.repeat, modes.repeats[1]);
  });

  testWidgets('a burst on the one action asks the host once', (tester) async {
    final done = Completer<void>();
    var asked = 0;
    await FullPlayerSkinRig.pumpControls(
      tester,
      rig: FullPlayerRig(
        policy: FullPlayerPolicy.ios,
        onAction: (action, item) {
          asked++;
          return done.future;
        },
      ),
      style: FullPlayerStyle.ios,
      size: const Size(390, 800),
    );
    for (var i = 0; i < 4; i++) {
      await tester.tap(part(FullPlayerPart.actions));
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(asked, 1);
    done.complete();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  });

  testWidgets('the actions have a menu; a burst asks the host once', (
    tester,
  ) async {
    final rig = await android(tester);
    await tester.tap(part(FullPlayerPart.actions));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Save to music'), findsOneWidget);
    expect(find.text('Play on another device'), findsNothing);
    await tester.tap(find.text('Forward'));
    await tester.tap(find.text('Forward'), warnIfMissed: false);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(rig.rig.asked, [(FullPlayerAction.forward, rig.rig.songs[2])]);
  });

  testWidgets('one action alone is the button itself', (tester) async {
    final rig = await ios(tester);
    await tester.tap(part(FullPlayerPart.actions));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(rig.rig.asked, [(FullPlayerAction.share, rig.rig.songs[2])]);
  });

  testWidgets('another device is in that menu', (tester) async {
    final rig = await android(tester, rig: FullPlayerRig(hasCast: true));
    rig.rig.cast.state.value = const PlayerCastState.connected('Kitchen');
    await tester.pump();
    await tester.tap(part(FullPlayerPart.actions));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.tap(find.text('Playing on Kitchen'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(rig.rig.cast.chosen, [rig.rig.songs[2]]);
  });

  testWidgets('the speed button is the bar\'s, its menu opens at a hold', (
    tester,
  ) async {
    final rig = await android(tester);
    expect(find.byType(PlayerSpeedControl), findsOneWidget);
    await tester.longPress(part(FullPlayerPart.speed));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.tap(find.text('Fast'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(rig.rig.shown.speed, 1.5);
  });

  testWidgets('a short track has no speed button', (tester) async {
    final rig = FullPlayerRig();
    rig.songs[2] = FullPlayerRig.song(2, length: const Duration(minutes: 3));
    await android(tester, rig: rig);
    expect(part(FullPlayerPart.speed), findsNothing);
  });

  testWidgets('a press on the cover tells where it is', (tester) async {
    Rect? told;
    final rig = await FullPlayerSkinRig.pumpControls(
      tester,
      rig: FullPlayerRig(policy: FullPlayerPolicy.ios),
      style: FullPlayerStyle.ios,
      onCover: (rect) => told = rect,
    );
    await tester.tap(part(FullPlayerPart.cover));
    // A track without a picture has nothing to show large.
    expect(told, isNull);
    expect(
      rig.rectOf(FullPlayerPart.cover),
      const Rect.fromLTWH(16, 18, 46, 46),
    );
  });

  group('a host replaces', () {
    testWidgets('a size', (tester) async {
      final rig = await android(tester);
      const style = FullPlayerStyle.android;
      rig.style.value = style.copyWith(
        controls: style.controls.copyWith(
          height: 240,
          line: style.controls.line.copyWith(top: 100),
        ),
      );
      await tester.pump();
      expect(tester.getSize(find.byType(FullPlayerControls)).height, 240);
      expect(rig.rectOf(FullPlayerPart.line).top, 100);
    });

    testWidgets('a part', (tester) async {
      await FullPlayerSkinRig.pumpControls(
        tester,
        slots: FullPlayerSlots(
          parts: {
            FullPlayerPart.toggle: (context, view, stock) =>
                Text('mine: ${view.shown.phase.name}'),
          },
        ),
      );
      expect(find.text('mine: playing'), findsOneWidget);
    });

    testWidgets('a menu', (tester) async {
      await FullPlayerSkinRig.pumpControls(
        tester,
        slots: FullPlayerSlots(
          actionEntries: (context, view, item, stock) => [
            ChromeMenuEntry.action(
              id: 'mine',
              label: 'About ${item.key.id}',
              onSelected: () {},
            ),
          ],
        ),
      );
      await tester.tap(part(FullPlayerPart.actions));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('About 2'), findsOneWidget);
      expect(find.text('Forward'), findsNothing);
    });

    testWidgets('the colours', (tester) async {
      const palette = ChromePalette.light();
      const own = Color(0xFF123456);
      await FullPlayerSkinRig.pumpControls(
        tester,
        theme: ChromeThemeData.fromPalette(
          palette,
          fullPlayer: FullPlayerTokens.fromPalette(
            palette,
          ).copyWith(title: own),
        ),
      );
      final title = tester.widget<RichText>(
        find.descendant(
          of: part(FullPlayerPart.title),
          matching: find.byType(RichText),
        ),
      );
      final words = (title.text as TextSpan).children!.first as TextSpan;
      expect((words.children?.first as TextSpan? ?? words).style!.color, own);
    });
  });
}

/// Where the menu that is up stands: its rows, from the first to the last.
Rect _menuRect(WidgetTester tester) => tester
    .renderObjectList<RenderBox>(find.byType(ChromeMenuRow))
    .map((row) => row.localToGlobal(Offset.zero) & row.size)
    .reduce((a, b) => a.expandToInclude(b));
