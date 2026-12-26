/// The line of a sound picker's volume.
library;

import 'package:chat_ui/src/sound_picker/skin/sound_picker_volume.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_events.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

import 'sound_picker_skin_rig.dart';

void main() {
  Future<SoundPickerSkinRig> pump(
    WidgetTester tester, {
    TextDirection direction = TextDirection.ltr,
  }) async {
    final rig = SoundPickerSkinRig(tester, platform: SoundPlatform.desktop);
    await rig.pump(size: const Size(800, 700), direction: direction);
    return rig;
  }

  Rect lineOf(WidgetTester tester) =>
      tester.getRect(find.byKey(SoundPickerVolume.lineKey));

  testWidgets('follows the pointer and is heard once it is let go', (
    tester,
  ) async {
    final rig = await pump(tester);
    expect(find.text('100%'), findsOneWidget);
    final line = lineOf(tester);

    final pointer = await tester.startGesture(line.center);
    await tester.pump();
    await pointer.moveBy(const Offset(-30, 0));
    await tester.pump();
    await pointer.moveTo(line.centerLeft);
    await tester.pump();
    expect(find.text('1%'), findsOneWidget);
    expect(rig.previews, isEmpty);

    await pointer.moveTo(line.center);
    await pointer.up();
    await tester.pumpAndSettle();
    expect(rig.picker.value.volume, closeTo(0.5, 0.011));
    expect(rig.previews.whereType<SoundPreview$Play>(), hasLength(1));
  });

  testWidgets('goes to where it is pressed', (tester) async {
    final rig = await pump(tester);
    await tester.tapAt(lineOf(tester).center);
    await tester.pumpAndSettle();
    expect(rig.picker.value.volume, closeTo(0.5, 0.011));
    expect(rig.previews.whereType<SoundPreview$Play>(), hasLength(1));
  });

  testWidgets('pressed in a burst never sounds twice at a time', (
    tester,
  ) async {
    final rig = await pump(tester);
    final middle = lineOf(tester).center;
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(middle);
    }
    await tester.pumpAndSettle();
    var sounding = 0;
    for (final preview in rig.previews) {
      sounding += preview is SoundPreview$Play ? 1 : -1;
      expect(sounding, lessThanOrEqualTo(1));
    }
    expect(rig.previews.whereType<SoundPreview$Play>(), isNotEmpty);
  });

  testWidgets('read from right to left is loudest at the left', (tester) async {
    final rig = await pump(tester, direction: TextDirection.rtl);
    final line = lineOf(tester);
    await tester.tapAt(line.centerLeft + const Offset(1, 0));
    expect(rig.picker.value.volume, 1);
    await tester.tapAt(line.centerRight - const Offset(1, 0));
    await tester.pumpAndSettle();
    expect(rig.picker.value.volume, 0.01);
  });

  testWidgets('is stepped by a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    final rig = await pump(tester);
    final node = tester.getSemantics(find.byKey(SoundPickerVolume.lineKey));
    expect(
      node,
      isSemantics(
        label: 'Volume',
        value: '100%',
        decreasedValue: '95%',
        isSlider: true,
        hasDecreaseAction: true,
      ),
    );
    tester.semantics.decrease(find.semantics.byLabel('Volume').last);
    await tester.pumpAndSettle();
    expect(rig.picker.value.volume, 0.95);
    semantics.dispose();
  });

  testWidgets('goes where nothing sounds and comes back', (tester) async {
    await pump(tester);
    final box = find.byType(SoundPickerVolume);
    await tester.tap(find.text('No sound'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    final half = tester.getRect(find.text('Cancel')).top;
    await tester.pumpAndSettle();
    expect(box.hitTestable(), findsNothing);
    expect(tester.getRect(find.text('Cancel')).top, isNot(half));

    await tester.tap(find.text('Default'));
    await tester.pumpAndSettle();
    expect(box.hitTestable(), findsOneWidget);
  });
}
