/// A voice played once: a press opens it on a surface of its own, and once
/// it is closed its message says that it is over.
///
/// **Seam:** `ChatScreen` over the composed dependencies with fake engines.
library;

import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/media_bubble.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/sound_screen_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const gone = 'Expired voice message';

  testWidgets('it opens on its surface, not in the bar, and is over once it '
      'is closed', (tester) async {
    final rig = await SoundScreenRig.pump(tester, playsOnce: true);
    expect(find.text(gone), findsNothing);

    await rig.press(59);
    expect(find.byKey(ViewOnceSurface.closeKey), findsOneWidget);
    expect(rig.dependencies.playback.once!.value.request?.timeLabel, '10:00');
    expect(find.byType(PlayerBarRow), findsNothing);
    expect(rig.engines.live, hasLength(1));
    expectChromeText(
      tester,
      within: find.ancestor(
        of: find.byKey(ViewOnceSurface.closeKey),
        matching: find.byType(ViewOnceScope),
      ),
    );

    await tester.tap(find.byKey(ViewOnceSurface.closeKey));
    await rig.settle(40);
    expect(find.byKey(ViewOnceSurface.closeKey), findsNothing);
    expect(rig.engines.live, isEmpty);
    // A line of the chat in the middle of it, in no bubble.
    expect(find.text(gone), findsOneWidget);
    expect(rig.row(59), findsNothing);
    expect(
      tester.getCenter(find.text(gone)).dx,
      moreOrLessEquals(
        tester.getCenter(find.byType(ChatScreen)).dx,
        epsilon: 1,
      ),
    );
    // The other voice is as it was.
    expect(rig.row(58), findsOneWidget);
    expect(
      rig.dependencies.playback.spent.has(SoundScreenRig.chat, 59),
      isTrue,
    );
    await rig.leave();
  });

  testWidgets('a round video leaves the same line, with no circle and no '
      'bubble around it', (tester) async {
    final rig = await SoundScreenRig.pump(
      tester,
      playsOnce: true,
      endsInRound: true,
    );
    expect(rig.row(59), findsOneWidget);
    await rig.elsewhere(
      (server) => server.openContent(SoundScreenRig.chat, [59]),
    );

    expect(rig.row(59), findsNothing);
    final line = find.byType(SpentMediaLine);
    expect(
      find.descendant(of: line, matching: find.text('Expired video message')),
      findsOneWidget,
    );
    expect(
      find.ancestor(of: line, matching: find.byType(MediaBubble)),
      findsNothing,
    );
    await rig.leave();
  });

  testWidgets('one played on another device is over here too', (tester) async {
    final rig = await SoundScreenRig.pump(tester, playsOnce: true);
    await rig.elsewhere(
      (server) => server.openContent(SoundScreenRig.chat, [58, 59]),
    );

    expect(find.text(gone), findsOneWidget);
    expect(rig.row(58), findsOneWidget, reason: 'that one stays');
    await rig.leave();
  });

  testWidgets('the server hears of it as it opens, and its surface stays '
      'until it is closed', (tester) async {
    final rig = await SoundScreenRig.pump(tester, playsOnce: true);
    await rig.press(59);
    await rig.elsewhere((_) {});

    expect(rig.server.openedIn(SoundScreenRig.chat).keys, {59});
    expect(find.byKey(ViewOnceSurface.closeKey), findsOneWidget);
    expect(find.text(gone), findsNothing);
    await tester.tap(find.byKey(ViewOnceSurface.closeKey));
    await rig.settle(40);
    expect(find.text(gone), findsOneWidget);
    await rig.leave();
  });

  testWidgets('a burst of presses opens it once', (tester) async {
    final rig = await SoundScreenRig.pump(tester, playsOnce: true);
    final rect = tester.getRect(rig.row(59));
    final control = rect.topLeft + Offset(34, rect.height / 2 - 4);
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(control);
    }
    await rig.settle();
    expect(find.byKey(ViewOnceSurface.closeKey), findsOneWidget);
    expect(rig.engines.live, hasLength(1));
    await tester.tap(find.byKey(ViewOnceSurface.closeKey));
    await rig.settle(40);
    await rig.leave();
  });

  testWidgets('without an engine it says so and stays', (tester) async {
    final rig = await SoundScreenRig.pump(
      tester,
      playsOnce: true,
      canPlay: false,
    );
    await rig.press(59);
    expect(find.byKey(ViewOnceSurface.closeKey), findsNothing);
    expect(find.text("This file can't be played."), findsOneWidget);
    expect(find.text(gone), findsNothing);
    await rig.leave();
  });
}
