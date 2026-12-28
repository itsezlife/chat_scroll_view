import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart';

import '../full_player_rig.dart';
import 'full_player_skin_rig.dart';

void main() {
  final panel = find.byType(FullPlayerPanel);
  const mac = TargetPlatformVariant({TargetPlatform.macOS});

  Future<FullPlayerSkinRig> pump(
    WidgetTester tester, {
    int count = 5,
    int at = 2,
    FullPlayerSlots slots = const FullPlayerSlots(),
  }) => FullPlayerSkinRig.pumpOpener(
    tester,
    rig: FullPlayerRig(policy: FullPlayerPolicy.desktop, count: count),
    style: FullPlayerStyle.desktop,
    size: const Size(1000, 700),
    padding: EdgeInsets.zero,
    slots: slots,
    at: at,
  );

  testWidgets('stands under the bar with a head and its rows', (tester) async {
    final rig = await pump(tester);
    expect(rig.didOpen, isTrue);
    expectChromeText(tester, within: panel);
    final rect = tester.getRect(panel);
    // 36 + 6 + 5 * 49 + 12.
    expect(rect.size, const Size(344, 299));
    // The first picture's middle is under the bar's start: 100 - 17 - 18.
    expect(rect.topLeft, const Offset(65, 40));
    expect(tester.getRect(rig.row(4)), const Rect.fromLTWH(65, 82, 344, 49));
  }, variant: mac);

  testWidgets('no more than 280 of rows, the one that plays in view', (
    tester,
  ) async {
    final rig = await pump(tester, count: 40, at: 5);
    expect(tester.getSize(panel).height, 36 + 6 + 280 + 12);
    expect(
      tester.getRect(panel).contains(tester.getCenter(rig.row(5))),
      isTrue,
    );
  }, variant: mac);

  testWidgets('built again on every frame it comes and goes in its time, and '
      'is gone once', (tester) async {
    final isLeaving = ValueNotifier(false);
    addTearDown(isLeaving.dispose);
    var gone = 0;
    late StateSetter again;
    await FullPlayerSkinRig.pump(
      tester,
      rig: FullPlayerRig(policy: FullPlayerPolicy.desktop),
      style: FullPlayerStyle.desktop,
      size: const Size(1000, 700),
      builder: (context, rig) => StatefulBuilder(
        builder: (context, setState) {
          again = setState;
          return FullPlayerPanelLayer(
            panel: FullPlayerPanel(full: rig.full, style: rig.style.value),
            anchor: const Rect.fromLTWH(100, 0, 200, 40),
            isLeaving: isLeaving.value,
            onLeave: () {},
            onGone: () => gone++,
          );
        },
      ),
    );
    double seen() => tester
        .widget<FadeTransition>(
          find.ancestor(of: panel, matching: find.byType(FadeTransition)).first,
        )
        .opacity
        .value;
    final fade = FullPlayerStyle.desktop.panel.fade.duration;
    Future<void> runs() async {
      const frame = Duration(milliseconds: 10);
      for (var time = Duration.zero; time < fade; time += frame) {
        again(() {});
        await tester.pump(frame);
      }
      await tester.pump(frame);
    }

    await runs();
    expect(seen(), 1);
    isLeaving.value = true;
    await runs();
    expect(seen(), 0);
    for (var frame = 0; frame < 3; frame++) {
      again(() {});
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(gone, 1);
  }, variant: mac);

  testWidgets('one track has no panel', (tester) async {
    final rig = await pump(tester, count: 1, at: 0);
    expect(rig.didOpen, isFalse);
    expect(panel, findsNothing);
  }, variant: mac);

  testWidgets('goes once the pointer has left it and the bar', (tester) async {
    final rig = await pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(200, 20));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(const Offset(210, 20));
    await rig.settle();
    expect(panel, findsOneWidget);
    await mouse.moveTo(tester.getCenter(panel));
    await rig.settle();
    expect(panel, findsOneWidget);
    await mouse.moveTo(const Offset(800, 500));
    await tester.pump(const Duration(milliseconds: 250));
    expect(panel, findsOneWidget);
    await rig.settle();
    expect(panel, findsNothing);
    expect(rig.presenter.isOpen, isFalse);
  }, variant: mac);

  testWidgets('has the order in a menu, one at a burst', (tester) async {
    final rig = await pump(tester);
    final order = FullPlayerSkinRig.part(FullPlayerPart.order);
    await tester.tap(order);
    await tester.tap(order, warnIfMissed: false);
    await rig.settle();
    expect(find.text('Shuffle'), findsOneWidget);
    await tester.tap(find.text('Shuffle'));
    await rig.settle();
    expect(rig.rig.shown.order, PlaybackOrder.shuffled);
  }, variant: mac);

  testWidgets('a row plays its track', (tester) async {
    final rig = await pump(tester);
    await tester.tap(rig.row(1));
    await tester.pump();
    expect(rig.rig.shown.item.key.id, '1');
    await rig.settle();
  }, variant: mac);

  testWidgets('a window that has no room for it closes it', (tester) async {
    final rig = await pump(tester);
    tester.view.physicalSize = const Size(400, 700);
    await rig.settle();
    expect(panel, findsNothing);
    expect(rig.presenter.isOpen, isFalse);
  }, variant: mac);

  testWidgets('a host draws its head', (tester) async {
    await pump(
      tester,
      slots: FullPlayerSlots(
        panelHead: (context, view, stock) => const Text('mine'),
      ),
    );
    expect(find.text('mine'), findsOneWidget);
  }, variant: mac);
}
