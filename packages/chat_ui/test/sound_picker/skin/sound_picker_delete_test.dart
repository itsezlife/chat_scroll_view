/// The ways to delete a tone, one per platform.
library;

import 'package:chrome_foundation/testing.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

import 'sound_picker_skin_rig.dart';

void main() {
  group('held', () {
    Future<SoundPickerSkinRig> held(WidgetTester tester) async {
      final rig = SoundPickerSkinRig(tester, platform: SoundPlatform.android);
      await rig.pump();
      await tester.longPress(find.text('Knock'));
      await tester.pumpAndSettle();
      return rig;
    }

    testWidgets("a tone of the user's own is selected, and taps select more", (
      tester,
    ) async {
      final rig = await held(tester);
      expect(find.text('1 selected'), findsOneWidget);
      expect(rig.previews, isEmpty);

      await tester.tap(find.text('Whistle'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      // The rest is not to be selected, and is not chosen by mistake.
      await tester.tap(find.text('Bell'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      expect(rig.previews, isEmpty);
      expectChromeText(tester);

      await tester.tap(find.bySemanticsLabel('Cancel'));
      await tester.pumpAndSettle();
      expect(rig.actions.isSelecting, isFalse);
      expect(find.text('Notification sound'), findsOneWidget);
      expect(rig.leaves, 0);
    });

    testWidgets('a tone of the app is not selected', (tester) async {
      final rig = SoundPickerSkinRig(tester, platform: SoundPlatform.android);
      await rig.pump();
      await tester.longPress(find.text('Bell'));
      await tester.pumpAndSettle();
      expect(rig.actions.isSelecting, isFalse);
    });

    testWidgets('it is deleted once the user says so', (tester) async {
      final rig = await held(tester);
      final delete = find.bySemanticsLabel('Delete');
      await tester.tap(delete);
      await tester.tap(delete, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Delete tone'), findsOneWidget);
      expect(find.textContaining('Knock'), findsWidgets);
      expect(rig.picker.value.tones, hasLength(4));

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(rig.picker.value.tones, hasLength(3));
      expect(find.text('Knock'), findsNothing);
      expect(rig.actions.isSelecting, isFalse);
    });

    testWidgets('it is shared, once in a burst', (tester) async {
      final rig = await held(tester);
      final share = find.bySemanticsLabel('Share');
      await tester.tap(share);
      await tester.tap(share, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(rig.shared.single.single.title, 'Knock');
    });

    testWidgets('back ends the selection first', (tester) async {
      final rig = await held(tester);
      expect(rig.actions.isSelecting, isTrue);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(rig.actions.isSelecting, isFalse);
      expect(find.text('Notification sound'), findsOneWidget);
    });
  });

  group('clicked', () {
    testWidgets('by the other button it offers to delete, and is not asked '
        'again', (tester) async {
      final rig = SoundPickerSkinRig(tester, platform: SoundPlatform.desktop);
      await rig.pump(size: const Size(800, 700));
      await tester.tap(find.text('Knock'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsOneWidget);
      expectChromeText(tester);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Knock'), findsNothing);
      expect(find.text('Delete tone'), findsNothing);
      expect(rig.picker.value.tones, hasLength(3));
    });

    testWidgets('in a burst it never has two menus', (tester) async {
      final rig = SoundPickerSkinRig(tester, platform: SoundPlatform.desktop);
      await rig.pump(size: const Size(800, 700));
      for (var i = 0; i < 5; i++) {
        await tester.tap(
          find.text('Knock'),
          buttons: kSecondaryButton,
          warnIfMissed: false,
        );
        await tester.pump(const Duration(milliseconds: 20));
        expect(find.text('Delete'), anyOf(findsNothing, findsOneWidget));
      }
      await tester.pumpAndSettle();
      expect(rig.picker.value.tones, hasLength(4));
    });

    testWidgets('a tone of the app offers nothing', (tester) async {
      final rig = SoundPickerSkinRig(tester, platform: SoundPlatform.desktop);
      await rig.pump(size: const Size(800, 700));
      await tester.tap(find.text('Bell'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsNothing);
    });
  });

  testWidgets('a screen reader has the action on the row on every '
      'platform', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final platform in const [
      SoundPlatform.android,
      SoundPlatform.ios,
      SoundPlatform.desktop,
    ]) {
      final rig = SoundPickerSkinRig(tester, platform: platform);
      await rig.pump(size: const Size(700, 900));
      const action = CustomSemanticsAction(label: 'Delete');
      expect(
        tester.getSemantics(rig.row('Knock')),
        isSemantics(
          label: 'Knock',
          isChecked: false,
          hasCheckedState: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
          customActions: [action],
        ),
      );
      expect(
        tester.getSemantics(rig.row('Bell')),
        isNot(isSemantics(customActions: [action])),
      );
      await tester.pumpWidget(const SizedBox());
    }
    semantics.dispose();
  });
}
