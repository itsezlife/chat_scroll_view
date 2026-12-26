import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart';

import '../player_bar_rig.dart';
import 'player_bar_skin_rig.dart';

void main() {
  group('on Android', () {
    testWidgets('a voice has play, one line, its speed and a close', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      expect(tester.getSize(find.byType(PlayerBarRow)), const Size(370, 36));
      Rect at(PlayerBarPart part) => rig.rectOf(PlayerBarSkinRig.part(part));
      expect(at(PlayerBarPart.toggle), const Rect.fromLTWH(3, 0, 36, 36));
      expect(at(PlayerBarPart.close), const Rect.fromLTWH(330, 0, 36, 36));
      expect(at(PlayerBarPart.speed), const Rect.fromLTWH(298, 0, 36, 36));
      final text = rig.rectOf(PlayerBarSkinRig.text);
      expect(text.left, 37);
      expect(text.right, 290);
      expect(text.center.dy, closeTo(18, 0.5));
    });

    testWidgets('a short song has no speed, and the text its room', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(
        tester,
        item: PlayerBarRig.music('song'),
      );
      expect(PlayerBarSkinRig.part(PlayerBarPart.speed), findsNothing);
      expect(rig.rectOf(PlayerBarSkinRig.text).right, 334);
    });

    testWidgets('the row mirrors, its line does not', (tester) async {
      final rig = await PlayerBarSkinRig.pump(
        tester,
        direction: TextDirection.rtl,
      );
      expect(
        rig.rectOf(PlayerBarSkinRig.part(PlayerBarPart.toggle)),
        const Rect.fromLTWH(331, 0, 36, 36),
      );
      expect(
        rig.rectOf(PlayerBarSkinRig.part(PlayerBarPart.close)),
        const Rect.fromLTWH(4, 0, 36, 36),
      );
    });
  });

  testWidgets('iOS: two lines in the middle, 109 from each side', (
    tester,
  ) async {
    final rig = await PlayerBarSkinRig.pump(
      tester,
      platform: SoundPlatform.ios,
    );
    expect(tester.getSize(find.byType(PlayerBarRow)).height, 40);
    expect(
      rig.rectOf(PlayerBarSkinRig.part(PlayerBarPart.speed)),
      const Rect.fromLTWH(301, -1, 30, 40),
    );
    final text = rig.rectOf(PlayerBarSkinRig.text);
    expect((text.left, text.right), (109, 261));
  });

  testWidgets('the desktop: neighbours only while one leads somewhere', (
    tester,
  ) async {
    final alone = await PlayerBarSkinRig.pump(
      tester,
      platform: SoundPlatform.desktop,
      item: PlayerBarRig.music('song'),
      width: 800,
    );
    expect(PlayerBarSkinRig.part(PlayerBarPart.previous), findsNothing);
    expect(alone.rectOf(PlayerBarSkinRig.part(PlayerBarPart.toggle)).left, 9);
    alone.rig.player.play(
      PlayerBarRig.music('song'),
      queue: PlaybackList([
        PlayerBarRig.music('song'),
        PlayerBarRig.music('next'),
      ]),
    );
    await tester.pump();
    double left(PlayerBarPart part) =>
        alone.rectOf(PlayerBarSkinRig.part(part)).left;
    expect(left(PlayerBarPart.previous), 9);
    expect(left(PlayerBarPart.toggle), 34);
    expect(left(PlayerBarPart.next), 59);
    expect(left(PlayerBarPart.close), 761);
    expect(left(PlayerBarPart.repeat), 731);
    expect(left(PlayerBarPart.order), 701);
    expect(left(PlayerBarPart.volume), 667);
    final time = alone.rectOf(PlayerBarSkinRig.part(PlayerBarPart.time));
    expect(time.right, 663);
    expect(
      alone.rectOf(PlayerBarSkinRig.text).right,
      closeTo(time.left - 8, 0.01),
    );
  });

  testWidgets('the web: three buttons, two lines, four more', (tester) async {
    final rig = await PlayerBarSkinRig.pump(
      tester,
      platform: SoundPlatform.web,
      item: PlayerBarRig.music('song'),
      width: 800,
    );
    expect(tester.getSize(find.byType(PlayerBarRow)).height, 48);
    double left(PlayerBarPart part) =>
        rig.rectOf(PlayerBarSkinRig.part(part)).left;
    expect(left(PlayerBarPart.previous), 4);
    expect(left(PlayerBarPart.next), 84);
    expect(left(PlayerBarPart.close), 756);
    expect(left(PlayerBarPart.repeat), 716);
    expect(left(PlayerBarPart.speed), 676);
    expect(left(PlayerBarPart.volume), 636);
    final text = rig.rectOf(PlayerBarSkinRig.text);
    expect((text.left, text.right), (128, 628));
  });
}
