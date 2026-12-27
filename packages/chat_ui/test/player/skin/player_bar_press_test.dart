/// A press on one control of the player's bar or of the full player is that
/// control's alone: the row under it shows no press and hears no tap.
///
/// **Seam:** `PlayerBarRow` over a fake player on every platform, and the
/// full player's rows; the feedback is read from what a `ChromeInk` paints.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart';

import '../../full_player/skin/full_player_skin_rig.dart';
import '../player_bar_rig.dart';
import 'player_bar_skin_rig.dart';

void main() {
  // Whether [ink] shows a press now.
  bool isPressed(WidgetTester tester, Finder ink) =>
      ((paints..circle()) as Matcher).matches(
        tester.renderObject(ink),
        <Object?, Object?>{},
      );

  Finder paint(Finder of) => find
      .descendant(
        of: find.descendant(
          of: of,
          matching: find.byType(ChromeInk),
          matchRoot: true,
        ),
        matching: find.byType(CustomPaint),
      )
      .first;

  Future<TestGesture> press(WidgetTester tester, Offset at) async {
    final finger = await tester.startGesture(at);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    return finger;
  }

  final songs = [
    for (final name in ['a', 'b', 'c'])
      PlayerBarRig.music(name, length: const Duration(minutes: 30)),
  ];

  for (final platform in SoundPlatform.values) {
    for (final (name, item) in [
      ('a voice', PlayerBarRig.voice('v')),
      ('music', songs[1]),
    ]) {
      testWidgets('$platform, $name: a control pressed, the row idle', (
        tester,
      ) async {
        final rig = await PlayerBarSkinRig.pump(
          tester,
          platform: platform,
          item: item,
          queue: item == songs[1] ? PlaybackList(songs) : null,
          width: 800,
        );
        final surface = paint(find.byType(PlayerBarSurface));
        var seen = 0;
        for (final part in PlayerBarPart.values) {
          final control = PlayerBarSkinRig.part(part);
          if (part == PlayerBarPart.time || control.evaluate().isEmpty) {
            continue;
          }
          final ink = find.descendant(
            of: control,
            matching: find.byType(ChromeInk),
          );
          // One with nothing to do shows nothing.
          final isOn = tester.widget<ChromeInk>(ink).onTap != null;
          seen++;
          final finger = await press(tester, tester.getCenter(control));
          expect(isPressed(tester, paint(control)), isOn, reason: '$part');
          expect(isPressed(tester, surface), isFalse, reason: '$part');
          await finger.cancel();
          await tester.pumpAndSettle();
        }
        expect(seen, greaterThanOrEqualTo(2));
        expect(rig.rig.opened, isEmpty);
        // The row still shows its own.
        final finger = await press(
          tester,
          tester.getCenter(PlayerBarSkinRig.text),
        );
        expect(
          isPressed(tester, surface),
          rig.rig.shown.opens != PlayerBarOpens.nothing,
        );
        await finger.cancel();
        await tester.pumpAndSettle();
      });
    }
  }

  testWidgets("the full player: a track's button pressed, its row idle", (
    tester,
  ) async {
    final rig = await FullPlayerSkinRig.pumpOpener(tester);
    final row = rig.row(3);
    final button = find.descendant(
      of: row,
      matching: find.byType(FullPlayerButton),
    );
    var finger = await press(tester, tester.getCenter(button));
    expect(isPressed(tester, paint(button)), isTrue);
    expect(isPressed(tester, paint(row)), isFalse);
    await finger.cancel();
    await rig.settle();
    finger = await press(tester, tester.getCenter(row));
    expect(isPressed(tester, paint(row)), isTrue);
    await finger.cancel();
    await rig.settle();
  });

  testWidgets('the full player: a control pressed, the line idle', (
    tester,
  ) async {
    final rig = await FullPlayerSkinRig.pumpControls(tester);
    var seen = 0;
    for (final part in FullPlayerPart.values) {
      final control = FullPlayerSkinRig.part(part);
      if (find
          .descendant(of: control, matching: find.byType(ChromeInk))
          .evaluate()
          .isEmpty) {
        continue;
      }
      seen++;
      final finger = await press(tester, tester.getCenter(control));
      expect(isPressed(tester, paint(control)), isTrue, reason: '$part');
      expect(rig.rig.shown.seekPosition, isNull, reason: '$part');
      await finger.cancel();
      await rig.settle();
    }
    expect(seen, greaterThanOrEqualTo(4));
  });
}
