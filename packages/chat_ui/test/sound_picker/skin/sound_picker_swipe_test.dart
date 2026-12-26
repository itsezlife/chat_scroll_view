/// A row of the user's tone pulled aside from its delete action.
library;

import 'package:chat_ui/src/sound_picker/skin/sound_picker_swipe.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

import 'sound_picker_skin_rig.dart';

void main() {
  Future<SoundPickerSkinRig> pump(
    WidgetTester tester, {
    TextDirection direction = TextDirection.ltr,
  }) async {
    final rig = SoundPickerSkinRig(tester, platform: SoundPlatform.ios);
    await rig.pump(size: const Size(390, 844), direction: direction);
    return rig;
  }

  // Slow enough not to be a fling.
  Future<void> pull(WidgetTester tester, String row, double by) async {
    await tester.timedDrag(
      find.text(row),
      Offset(by, 0),
      const Duration(seconds: 2),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('it stays open on its action, which asks and deletes', (
    tester,
  ) async {
    final rig = await pump(tester);
    final before = rig.rectOf('Knock').left;
    await pull(tester, 'Knock', -90);
    expect(rig.previews, isEmpty);
    expect(rig.rectOf('Knock').left, lessThan(before));
    // The pill is 10 from the card's end, which is 16 from the window's.
    final pill = tester.getRect(find.byKey(SoundPickerSwipe.pillKey));
    expect(pill.right, 390 - 16 - 10);
    expect(pill.height, 32);
    expect(before - rig.rectOf('Knock').left, pill.width + 20);
    expectChromeText(tester);

    await tester.tap(find.byKey(SoundPickerSwipe.pillKey));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpAndSettle();
    expect(find.text('Delete tone'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(find.text('Knock'), findsNothing);
    expect(rig.picker.value.tones, hasLength(3));
  });

  testWidgets('a burst on its action asks once', (tester) async {
    await pump(tester);
    await pull(tester, 'Knock', -90);
    final pill = tester.getCenter(find.byKey(SoundPickerSwipe.pillKey));
    await tester.tapAt(pill);
    await tester.tapAt(pill);
    await tester.tapAt(pill);
    await tester.pumpAndSettle();
    expect(find.text('Delete tone'), findsOneWidget);
  });

  testWidgets('one row is open at a time, and a tap closes it and chooses '
      'nothing', (tester) async {
    final rig = await pump(tester);
    final before = rig.rectOf('Knock').left;
    await pull(tester, 'Knock', -90);
    await pull(tester, 'Whistle', -90);
    expect(rig.rectOf('Knock').left, before);
    expect(rig.rectOf('Whistle').left, lessThan(before));

    await tester.tap(find.text('Whistle'));
    await tester.pumpAndSettle();
    expect(rig.rectOf('Whistle').left, before);
    expect(rig.previews, isEmpty);
  });

  testWidgets('pulled far and let go it asks at once', (tester) async {
    final rig = await pump(tester);
    final before = rig.rectOf('Knock').left;
    await pull(tester, 'Knock', -240);
    expect(find.text('Delete tone'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(rig.rectOf('Knock').left, before);
    expect(rig.picker.value.tones, hasLength(4));
  });

  testWidgets('a fling back closes it', (tester) async {
    final rig = await pump(tester);
    final before = rig.rectOf('Knock').left;
    await pull(tester, 'Knock', -90);
    await tester.fling(find.text('Knock'), const Offset(60, 0), 800);
    await tester.pumpAndSettle();
    expect(rig.rectOf('Knock').left, before);
  });

  testWidgets('read from right to left it is pulled the other way', (
    tester,
  ) async {
    final rig = await pump(tester, direction: TextDirection.rtl);
    final before = rig.rectOf('Knock').left;
    await pull(tester, 'Knock', 90);
    expect(rig.rectOf('Knock').left, greaterThan(before));
    expect(tester.getRect(find.byKey(SoundPickerSwipe.pillKey)).left, 26);
  });

  testWidgets('a tone of the app cannot be pulled', (tester) async {
    final rig = await pump(tester);
    final before = rig.rectOf('Bell').left;
    await pull(tester, 'Bell', -90);
    expect(rig.rectOf('Bell').left, before);
  });
}
