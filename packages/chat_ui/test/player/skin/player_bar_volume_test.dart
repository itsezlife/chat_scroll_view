import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

import '../player_bar_rig.dart';
import 'player_bar_skin_rig.dart';

void main() {
  final button = PlayerBarSkinRig.part(PlayerBarPart.volume);
  final slider = find.byType(PlayerBarVolumeSlider);

  Future<PlayerBarSkinRig> pump(
    WidgetTester tester, {
    SoundPlatform platform = SoundPlatform.desktop,
    double width = 800,
  }) => PlayerBarSkinRig.pump(
    tester,
    platform: platform,
    item: PlayerBarRig.music('song'),
    width: width,
  );

  ChromeIconId icon(WidgetTester tester) => tester
      .widget<ChromeIcon>(
        find.descendant(of: button, matching: find.byType(ChromeIcon)),
      )
      .id;

  testWidgets('a press mutes and lets it be heard again', (tester) async {
    final rig = await pump(tester);
    expect(icon(tester), ChromeIconId.volumeHigh);
    await tester.tap(button);
    await tester.pump();
    expect(rig.bar.volume.value.isMuted, isTrue);
    expect(icon(tester), ChromeIconId.muted);
    await tester.tap(button);
    await tester.tap(button);
    await tester.tap(button);
    await tester.pump();
    expect(rig.bar.volume.value.isMuted, isFalse);
  });

  testWidgets('a burst of presses ends where the last one leads', (
    tester,
  ) async {
    final rig = await pump(tester);
    // All of them before the next frame.
    for (var tap = 0; tap < 4; tap++) {
      await tester.tap(button);
    }
    await tester.pump();
    expect(rig.bar.volume.value.isMuted, isFalse);
    for (var tap = 0; tap < 5; tap++) {
      await tester.tap(button);
    }
    await tester.pump();
    expect(rig.bar.volume.value.isMuted, isTrue);
  });

  testWidgets('its glyph has fewer waves while it is low', (tester) async {
    final rig = await pump(tester);
    rig.bar.setVolume(0.5);
    await tester.pump();
    expect(icon(tester), ChromeIconId.volumeLow);
    rig.bar.setVolume(0);
    await tester.pump();
    expect(icon(tester), ChromeIconId.muted);
  });

  testWidgets('a pointer on it opens the slider under it, which stays while '
      'the pointer is on it', (tester) async {
    final rig = await pump(tester);
    final mouse = await rig.hover(button);
    await tester.pumpAndSettle();
    expect(slider, findsOneWidget);
    expectChromeText(tester);
    final box = tester.getRect(slider);
    expect(box.size, const Size(33, 112));
    expect(box.center.dx, closeTo(tester.getRect(button).center.dx, 0.5));
    await mouse.moveTo(box.center);
    await tester.pump(const Duration(seconds: 1));
    expect(slider, findsOneWidget);
    await mouse.moveTo(const Offset(20, 550));
    await tester.pump(const Duration(milliseconds: 310));
    await tester.pumpAndSettle();
    expect(slider, findsNothing);
  });

  testWidgets('a drag on the slider sets the volume: the top is the loudest', (
    tester,
  ) async {
    final rig = await pump(tester);
    await rig.hover(button);
    await tester.pumpAndSettle();
    final box = tester.getRect(slider);
    final finger = await tester.startGesture(box.center);
    expect(rig.bar.volume.value.level, closeTo(0.5, 0.01));
    await finger.moveTo(box.topCenter);
    expect(rig.bar.volume.value.level, 1);
    await finger.moveTo(box.bottomCenter + const Offset(0, 40));
    expect(rig.bar.volume.value.level, 0);
    await finger.up();
  });

  testWidgets('it goes with the row', (tester) async {
    final rig = await pump(tester);
    await rig.hover(button);
    await tester.pumpAndSettle();
    rig.bar.close();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  group('a narrow desktop row', () {
    testWidgets('hides what is at its end until a pointer comes', (
      tester,
    ) async {
      final rig = await pump(tester, width: 420);
      double room() => tester.getSize(PlayerBarSkinRig.text).width;
      final wide = room();
      // The close alone stays.
      expect(rig.rectOf(PlayerBarSkinRig.text).right, 420 - 39 - 8);
      expect(button.hitTestable(), findsNothing);
      await rig.hover(PlayerBarSkinRig.text);
      await tester.pumpAndSettle();
      expect(room(), lessThan(wide));
      expect(
        find
            .descendant(of: button, matching: find.byType(ChromeIcon))
            .hitTestable(),
        findsOneWidget,
      );
    });

    testWidgets('a wide one hides nothing', (tester) async {
      await pump(tester, width: 500);
      expect(
        find
            .descendant(of: button, matching: find.byType(ChromeIcon))
            .hitTestable(),
        findsOneWidget,
      );
    });
  });
}
