import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

import '../player_bar_rig.dart';
import 'player_bar_skin_rig.dart';

void main() {
  final button = PlayerBarSkinRig.part(PlayerBarPart.speed);
  final menu = find.byType(ChromeMenuSpeedSlider);

  ChromeRollingText words(WidgetTester tester) => tester.widget(
    find.descendant(of: button, matching: find.byType(ChromeRollingText)),
  );

  Future<TestGesture> hold(WidgetTester tester) async {
    final finger = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 400));
    return finger;
  }

  group('the button', () {
    testWidgets('goes to the next speed at each press, in the accent off 1', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      final tokens = PlayerBarTokens.fromPalette(const ChromePalette.light());
      expect(words(tester).text, '1X');
      expect(words(tester).style.color, tokens.icon);
      await tester.tap(button);
      await tester.pump();
      expect(rig.rig.shown.speed, 1.5);
      expect(words(tester).text, '1.5X');
      expect(words(tester).style.color, tokens.active);
      for (var tap = 0; tap < 4; tap++) {
        await tester.tap(button);
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(rig.rig.shown.speed, 2);
      await tester.pumpAndSettle();
      expect(words(tester).text, '2X');
    });

    testWidgets('its outline is as wide as the words', (tester) async {
      await PlayerBarSkinRig.pump(tester);
      final outline = find.byKey(PlayerSpeedControl.outlineKey);
      final narrow = tester.getSize(outline);
      expect(narrow.height, 13.5);
      final text = tester.getSize(
        find.descendant(of: button, matching: find.byType(ChromeRollingText)),
      );
      expect(narrow.width, closeTo(text.width + 6, 0.01));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(tester.getSize(outline).width, greaterThan(narrow.width));
    });

    testWidgets('says the speed it is at', (tester) async {
      await PlayerBarSkinRig.pump(tester);
      expect(find.bySemanticsLabel('Speed: 1x'), findsOneWidget);
    });
  });

  group('the menu', () {
    testWidgets('opens at a hold with the slider and the named steps', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      final finger = await hold(tester);
      expect(menu, findsOneWidget);
      expect(rig.rig.menus, 1);
      for (final name in ['Slow', 'Normal', 'Medium', 'Fast']) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      expectChromeText(tester);
      await finger.up();
      await tester.pumpAndSettle();
      expect(menu, findsOneWidget, reason: 'the lift pins it');
      expect(rig.rig.shown.speed, 1, reason: 'a hold is no press');

      await tester.tap(find.text('Fast'));
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
      expect(rig.rig.shown.speed, 1.5);
      expect(rig.rig.notices, [const PlayerBarNotice.speed(1.5)]);
    });

    testWidgets('the finger that holds picks the step it is lifted on', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      final finger = await hold(tester);
      await finger.moveTo(tester.getCenter(find.text('Slow')));
      await tester.pump();
      await finger.up();
      await tester.pumpAndSettle();
      expect(rig.rig.shown.speed, 0.5);
      expect(menu, findsNothing);
    });

    testWidgets('its slider sets the speed as it goes, and tells it once', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      await (await hold(tester)).up();
      await tester.pumpAndSettle();
      final slider = tester.getRect(menu);
      final finger = await tester.startGesture(slider.center);
      await finger.moveBy(const Offset(30, 0));
      await finger.moveBy(const Offset(30, 0));
      await tester.pump();
      final speed = rig.rig.shown.speed;
      expect(speed, isNot(1));
      await finger.up();
      expect(rig.rig.notices, isEmpty);
      await tester.tapAt(const Offset(20, 550));
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
      expect(rig.rig.notices, hasLength(1));
    });

    testWidgets('the slider and the steps stand on cards of their own', (
      tester,
    ) async {
      await PlayerBarSkinRig.pump(tester);
      await (await hold(tester)).up();
      await tester.pumpAndSettle();
      final cards = find.byKey(ChromeMenuCards.cardKey);
      expect(cards, findsNWidgets(2));
      final slider = tester.getRect(cards.first);
      final steps = tester.getRect(cards.last);
      expect(slider.height, 44);
      expect(steps.height, 48 * 6);
      expect(slider.width, steps.width);
      expect(slider.width, greaterThanOrEqualTo(196));
      expect(steps.top - slider.bottom, 6.5);
      expect(slider.top - tester.getRect(button).bottom, 2);
      final radii = [
        for (final card in tester.widgetList<DecoratedBox>(cards))
          (card.decoration as BoxDecoration).borderRadius,
      ];
      expect(radii, [BorderRadius.circular(6), BorderRadius.circular(12)]);
    });

    testWidgets('a step has its digits for an icon, a host may have dials', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      await (await hold(tester)).up();
      await tester.pumpAndSettle();
      expect(find.text('1.5x'), findsOneWidget);
      expect(find.byType(PlayerBarDial), findsNothing);
      // In the middle of the icon's place, 18 in and 24 wide.
      final card = tester.getRect(find.byKey(ChromeMenuCards.cardKey).last);
      expect(
        tester.getCenter(find.text('1.5x')).dx - card.left,
        closeTo(30, 0.5),
      );
      expect(tester.widget<ChromeMenuSpeedSlider>(menu).writesLabel, isFalse);
      expect(tester.widget<ChromeMenuSpeedSlider>(menu).range.stops, isEmpty);
      await tester.tapAt(const Offset(20, 550));
      await tester.pumpAndSettle();
      const android = PlayerBarStyle.android;
      rig.setStyle(
        android.copyWith(
          menu: android.menu.copyWith(stepIcon: PlayerBarStepIcon.dial),
        ),
      );
      await tester.pump();
      await (await hold(tester)).up();
      await tester.pumpAndSettle();
      expect(find.byType(PlayerBarDial), findsNWidgets(6));
      expect(find.text('1.5x'), findsNothing);
    });

    testWidgets('marks the step that plays', (tester) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      await (await hold(tester)).up();
      await tester.pumpAndSettle();
      Color? colour(String name) =>
          tester.widget<Text>(find.text(name)).style?.color;
      expect(colour('Normal'), isNot(colour('Fast')));
      final plain = colour('Fast');
      rig.bar.slideSpeed(1.5);
      await tester.pumpAndSettle();
      expect(colour('Normal'), plain);
      expect(colour('Fast'), isNot(plain));
    });

    testWidgets('goes with the bar', (tester) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      await (await hold(tester)).up();
      rig.bar.close();
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
    });

    testWidgets('goes with the row', (tester) async {
      await PlayerBarSkinRig.pump(tester);
      await (await hold(tester)).up();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('there is one, however often it is asked for', (tester) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      rig.bar
        ..holdSpeed()
        ..holdSpeed()
        ..holdSpeed();
      await tester.pumpAndSettle();
      expect(menu, findsOneWidget);
    });

    testWidgets('the web opens it at a press: digits and a check', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(
        tester,
        platform: SoundPlatform.web,
        item: PlayerBarRig.music('song'),
        width: 800,
      );
      await tester.tap(button);
      await tester.tap(button, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
      expect(find.text('1.5x'), findsOneWidget);
      await tester.tap(find.text('2x'));
      await tester.pumpAndSettle();
      expect(rig.rig.shown.speed, 2);
      expect(find.text('1.5x'), findsNothing);
    });

    testWidgets('the desktop opens it under a pointer and lets it go after', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(
        tester,
        platform: SoundPlatform.desktop,
        width: 800,
      );
      final mouse = await rig.hover(button);
      await tester.pumpAndSettle();
      expect(menu, findsOneWidget);
      await mouse.moveTo(tester.getCenter(find.text('Fast')));
      await tester.pump(const Duration(seconds: 1));
      expect(menu, findsOneWidget);
      await mouse.moveTo(const Offset(20, 550));
      await tester.pump(const Duration(milliseconds: 310));
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
    });

    testWidgets('a press on the button under it still changes the speed', (
      tester,
    ) async {
      final rig = await PlayerBarSkinRig.pump(
        tester,
        platform: SoundPlatform.desktop,
        width: 800,
      );
      final mouse = await rig.hover(button);
      await tester.pumpAndSettle();
      await mouse.down(tester.getCenter(button));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(rig.rig.shown.speed, rig.rig.player.policy.speeds.other);
    });

    testWidgets('a host puts its own rows in', (tester) async {
      await PlayerBarSkinRig.pump(
        tester,
        slots: PlayerBarSlots(
          menuEntries: (context, view, stock) => [
            stock.first,
            ChromeMenuEntry.action(
              id: 'mine',
              label: 'Mine',
              onSelected: () {},
            ),
          ],
        ),
      );
      await (await hold(tester)).up();
      await tester.pumpAndSettle();
      expect(find.text('Mine'), findsOneWidget);
      expect(find.text('Fast'), findsNothing);
    });
  });

  group('the hint', () {
    Future<void> tapOnce(WidgetTester tester) async {
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(ChromeTooltip), findsOneWidget);
    }

    testWidgets('comes under the button and goes by itself', (tester) async {
      await PlayerBarSkinRig.pump(tester);
      await tapOnce(tester);
      final hint = find.byType(ChromeTooltip);
      expect(hint, findsOneWidget);
      expect(
        tester.getRect(hint).top,
        greaterThan(tester.getRect(button).center.dy),
      );
      expectChromeText(tester);
      await tester.pump(const Duration(milliseconds: 2400));
      await tester.pumpAndSettle();
      expect(hint, findsNothing);
    });

    testWidgets('goes at a touch', (tester) async {
      final rig = await PlayerBarSkinRig.pump(tester);
      await tapOnce(tester);
      await tester.tapAt(const Offset(20, 500));
      await tester.pumpAndSettle();
      expect(find.byType(ChromeTooltip), findsNothing);
      expect(rig.rig.notices, contains(const PlayerBarNotice.holdForSpeeds()));
    });
  });
}
