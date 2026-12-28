import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart' show PlaybackOrder;

import '../player_bar_rig.dart';
import 'player_bar_skin_rig.dart';

void main() {
  final button = PlayerBarSkinRig.part(PlayerBarPart.order);
  final tokens = PlayerBarTokens.fromPalette(const ChromePalette.light());

  Future<PlayerBarSkinRig> pump(WidgetTester tester, {PlayerBarSlots? slots}) =>
      PlayerBarSkinRig.pump(
        tester,
        platform: SoundPlatform.desktop,
        item: PlayerBarRig.music('song'),
        slots: slots ?? const PlayerBarSlots(),
        width: 800,
      );

  ChromeIcon icon(WidgetTester tester) => tester.widget<ChromeIcon>(
    find.descendant(of: button, matching: find.byType(ChromeIcon)),
  );

  testWidgets('a press opens the orders; one of them is set and marked', (
    tester,
  ) async {
    final rig = await pump(tester);
    expect(
      (icon(tester).id, icon(tester).color),
      (ChromeIconId.reversed, tokens.icon),
    );
    for (var tap = 0; tap < 3; tap++) {
      await tester.tap(button);
    }
    await tester.pumpAndSettle();
    expect(find.text('Reverse order'), findsOneWidget);
    expectChromeText(tester);
    await tester.tap(find.text('Shuffle'));
    await tester.pumpAndSettle();
    expect(rig.rig.shown.order, PlaybackOrder.shuffled);
    expect(find.text('Shuffle'), findsNothing);
    expect(
      (icon(tester).id, icon(tester).color),
      (ChromeIconId.shuffle, tokens.active),
    );
  });

  testWidgets('the desktop opens it under a pointer and lets it go after', (
    tester,
  ) async {
    final rig = await pump(tester);
    final mouse = await rig.hover(button);
    await tester.pumpAndSettle();
    expect(find.text('Shuffle'), findsOneWidget);
    await mouse.moveTo(const Offset(20, 550));
    await tester.pump(const Duration(milliseconds: 310));
    await tester.pumpAndSettle();
    expect(find.text('Shuffle'), findsNothing);
  });

  testWidgets('a host puts its own rows in', (tester) async {
    await pump(
      tester,
      slots: PlayerBarSlots(
        orderEntries: (context, view, stock) => [stock.last],
      ),
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Shuffle'), findsOneWidget);
    expect(find.text('Reverse order'), findsNothing);
  });

  testWidgets('goes with the bar', (tester) async {
    final rig = await pump(tester);
    await tester.tap(button);
    await tester.pumpAndSettle();
    rig.bar.close();
    await tester.pumpAndSettle();
    expect(find.text('Shuffle'), findsNothing);
  });
}
