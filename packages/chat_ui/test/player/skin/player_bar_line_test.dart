import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/testing.dart';

import '../player_bar_rig.dart';
import 'player_bar_skin_rig.dart';

void main() {
  Future<PlayerBarSkinRig> pumpWeb(
    WidgetTester tester, {
    TextDirection direction = TextDirection.ltr,
  }) => PlayerBarSkinRig.pump(
    tester,
    platform: SoundPlatform.web,
    item: PlayerBarRig.music('song', length: const Duration(seconds: 100)),
    width: 800,
    direction: direction,
  );

  PlayerBarProgressLineState line(WidgetTester tester) =>
      tester.state(find.byType(PlayerBarProgressLine));

  FakePlaybackSlot music(PlayerBarSkinRig rig) => rig.rig.player.music;

  testWidgets('it follows the position by itself, and stands while paused', (
    tester,
  ) async {
    final rig = await PlayerBarSkinRig.pump(tester);
    expect(line(tester).frame.rect.width, 1 - 1);
    rig.rig.player.voice.position = const Duration(seconds: 5);
    await tester.pump(const Duration(milliseconds: 300));
    // The row is 370 wide, the line runs from 1 before it to 1 after.
    expect(line(tester).frame.rect, const Rect.fromLTRB(-1, 34, 185, 36));

    rig.bar.toggle();
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    expect(line(tester).frame.rect.right, 185);
  });

  testWidgets('a paused one follows a position that is moved elsewhere', (
    tester,
  ) async {
    final rig = await PlayerBarSkinRig.pump(tester);
    rig.bar.toggle();
    await tester.pumpAndSettle();
    expect(line(tester).frame.rect.width, 0);
    for (final (at, right) in [(5, 185.0), (2, 73.4)]) {
      rig.rig.player.voice.seekTo(Duration(seconds: at));
      await tester.pump();
      expect(line(tester).frame.rect.right, closeTo(right, .5));
    }
  });

  testWidgets('there is none where the policy has none', (tester) async {
    await PlayerBarSkinRig.pump(
      tester,
      platform: SoundPlatform.desktop,
      width: 800,
    );
    expect(find.byType(PlayerBarProgressLine), findsNothing);
  });

  testWidgets('a line that only shows lets the press through to the text', (
    tester,
  ) async {
    final rig = await PlayerBarSkinRig.pump(tester);
    await tester.tapAt(
      tester.getBottomLeft(find.byType(PlayerBarRow)) + const Offset(150, -3),
    );
    expect(rig.rig.opened, hasLength(1));
  });

  testWidgets('a pointer over it makes it higher', (tester) async {
    final rig = await pumpWeb(tester);
    expect(line(tester).frame.track.height, 2);
    await rig.hover(PlayerBarSkinRig.line);
    await tester.pump(const Duration(milliseconds: 200));
    expect(line(tester).frame.track.height, 4);
  });

  testWidgets('a press takes hold of the position, a drag moves it', (
    tester,
  ) async {
    final rig = await pumpWeb(tester);
    final row = tester.getBottomLeft(find.byType(PlayerBarRow));
    final finger = await tester.startGesture(row + const Offset(200, -2));
    await tester.pump();
    expect(rig.rig.shown.seekPosition, const Duration(seconds: 25));
    await finger.moveTo(row + const Offset(400, 90));
    await tester.pump();
    expect(rig.rig.shown.seekPosition, const Duration(seconds: 50));
    expect(line(tester).frame.rect.right, 400);
    await finger.up();
    await tester.pump();
    expect(rig.rig.shown.seekPosition, isNull);
    expect(music(rig).position, const Duration(seconds: 50));
  });

  testWidgets('it runs from left to right also where the text does not', (
    tester,
  ) async {
    final rig = await pumpWeb(tester, direction: TextDirection.rtl);
    final row = tester.getBottomLeft(find.byType(PlayerBarRow));
    final finger = await tester.startGesture(row + const Offset(200, -2));
    await tester.pump();
    expect(rig.rig.shown.seekPosition, const Duration(seconds: 25));
    await finger.up();
  });

  testWidgets('another button of the mouse holds nothing', (tester) async {
    final rig = await pumpWeb(tester);
    final row = tester.getBottomLeft(find.byType(PlayerBarRow));
    final mouse = await tester.startGesture(
      row + const Offset(200, -2),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await tester.pump();
    expect(rig.rig.shown.seekPosition, isNull);
    await mouse.up();
  });

  testWidgets('a gesture that is taken away lets the item go on', (
    tester,
  ) async {
    final rig = await pumpWeb(tester);
    final row = tester.getBottomLeft(find.byType(PlayerBarRow));
    final finger = await tester.startGesture(row + const Offset(200, -2));
    await tester.pump();
    await finger.cancel();
    await tester.pump();
    expect(rig.rig.shown.seekPosition, isNull);
    expect(rig.rig.shown.phase, PlayerBarPhase.playing);
  });

  testWidgets('a row that goes while the line is held lets it go', (
    tester,
  ) async {
    final rig = await pumpWeb(tester);
    final row = tester.getBottomLeft(find.byType(PlayerBarRow));
    await tester.startGesture(row + const Offset(200, -2));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    expect(rig.rig.shown.seekPosition, isNull);
  });

  testWidgets('the position is a slider to a screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    final rig = await pumpWeb(tester);
    final node = find.bySemanticsLabel('Position');
    expect(node, findsOneWidget);
    tester.semantics.increase(find.semantics.byLabel('Position'));
    await tester.pump();
    expect(music(rig).position, const Duration(seconds: 5));
    handle.dispose();
  });
}
