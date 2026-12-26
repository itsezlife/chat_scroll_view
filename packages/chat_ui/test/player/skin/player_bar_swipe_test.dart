import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart';

import '../player_bar_rig.dart';
import 'player_bar_skin_rig.dart';

void main() {
  Future<PlayerBarSkinRig> pump(
    WidgetTester tester, {
    SoundPlatform platform = SoundPlatform.ios,
  }) {
    final songs = [PlayerBarRig.music('one'), PlayerBarRig.music('two')];
    return PlayerBarSkinRig.pump(
      tester,
      platform: platform,
      item: songs.first,
      queue: PlaybackList(songs),
    );
  }

  double shift(WidgetTester tester) => tester
      .widget<PlayerBarSwipeText>(find.byType(PlayerBarSwipeText))
      .swipe
      .offset;

  final text = PlayerBarSkinRig.text;

  testWidgets('the text goes with the finger, past half of it to the next', (
    tester,
  ) async {
    final rig = await pump(tester);
    final width = tester.getSize(text).width;
    final finger = await tester.startGesture(tester.getCenter(text));
    await finger.moveBy(const Offset(-20, 0));
    final from = shift(tester);
    await finger.moveBy(Offset(-width * 0.6, 0));
    await tester.pump();
    expect(shift(tester) - from, closeTo(-width * 0.6, 0.01));
    await finger.up();
    await tester.pumpAndSettle();
    expect(rig.rig.shown.item.key.id, 'two');
    expect(shift(tester), 0);
    expect(rig.rig.opened, isEmpty);
  });

  testWidgets('a short slow one comes back, a quick one goes on', (
    tester,
  ) async {
    final rig = await pump(tester);
    final finger = await tester.startGesture(tester.getCenter(text));
    for (var step = 0; step < 6; step++) {
      await tester.pump(const Duration(milliseconds: 100));
      await finger.moveBy(const Offset(-5, 0));
    }
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pumpAndSettle();
    expect(rig.rig.shown.item.key.id, 'one');
    expect(shift(tester), 0);

    await tester.flingFrom(tester.getCenter(text), const Offset(-60, 0), 1200);
    await tester.pumpAndSettle();
    expect(rig.rig.shown.item.key.id, 'two');
  });

  testWidgets('where there is no neighbour it gives way and comes back', (
    tester,
  ) async {
    final rig = await pump(tester);
    final finger = await tester.startGesture(tester.getCenter(text));
    await finger.moveBy(const Offset(20, 0));
    final from = shift(tester);
    await finger.moveBy(const Offset(100, 0));
    await tester.pump();
    expect(shift(tester) - from, closeTo(35, 0.01));
    await finger.up();
    await tester.pumpAndSettle();
    expect(shift(tester), 0);
    expect(rig.rig.shown.item.key.id, 'one');
  });

  testWidgets('a burst of flings goes one item each', (tester) async {
    final songs = [for (var id = 0; id < 5; id++) PlayerBarRig.music('$id')];
    final rig = await PlayerBarSkinRig.pump(
      tester,
      platform: SoundPlatform.ios,
      item: songs.first,
      queue: PlaybackList(songs),
    );
    for (var fling = 0; fling < 2; fling++) {
      await tester.flingFrom(
        tester.getCenter(text),
        const Offset(-60, 0),
        1200,
      );
    }
    await tester.pumpAndSettle();
    expect(int.parse(rig.rig.shown.item.key.id), inInclusiveRange(1, 2));
    expect(shift(tester), 0);
  });

  testWidgets('there is none where the policy has none', (tester) async {
    final rig = await pump(tester, platform: SoundPlatform.android);
    await tester.flingFrom(tester.getCenter(text), const Offset(-150, 0), 1200);
    await tester.pumpAndSettle();
    expect(rig.rig.shown.item.key.id, 'one');
  });
}
