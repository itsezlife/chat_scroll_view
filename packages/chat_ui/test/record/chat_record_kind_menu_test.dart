/// The menu of what to record, where a click records.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import 'chat_record_skin_rig.dart';

void main() {
  final strings = ChromeStringsPresets.english.record!;
  final round = find.text(strings.roundKind);
  final voice = find.text(strings.voiceKind);
  const settle = Duration(milliseconds: 500);
  const hold = Duration(milliseconds: 420);

  Future<SkinRig> pump(
    WidgetTester tester, {
    ChromeMenuLook? look,
    ChatRecordKindEntries? entries,
    ChatRecordKindsPresenter? present,
    ChatRecordForms forms = ChatRecordForms.web,
    ChatRecordPolicy policy = ChatRecordPolicy.web,
  }) => SkinRig.pump(
    tester,
    forms: forms,
    policy: policy,
    input: ChromeInputClass.mouse,
    kindMenuLook: look,
    kindMenuEntries: entries,
    onOfferKinds: present,
  );

  Future<void> secondary(SkinRig rig) async {
    await rig.click(buttons: kSecondaryButton);
    await rig.run(settle);
  }

  testWidgets('a secondary click offers the other kind alone, over the '
      'button', (tester) async {
    final rig = await pump(tester);
    await secondary(rig);
    expect(round, findsOneWidget);
    expect(voice, findsNothing);
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    expect(tester.getRect(round).bottom, lessThan(rig.middle.dy));
    expect(tester.getRect(round).right, lessThanOrEqualTo(384));
    expectChromeText(tester);
    await tester.tap(round);
    await rig.run(settle);
    expect(round, findsNothing);
    expect(rig.record.value.kind, RecordKind.round);
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    await secondary(rig);
    expect(voice, findsOneWidget);
    expect(round, findsNothing);
    await tester.tapAt(const Offset(40, 40));
    await rig.run(settle);
    expect(voice, findsNothing);
    expect(rig.record.value.kind, RecordKind.round);
  });

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('a hold with the ${kind.name} opens it, and letting go on the '
        'button neither records nor closes it', (tester) async {
      final rig = await pump(tester);
      final press = await tester.startGesture(rig.middle, kind: kind);
      await tester.pump(const Duration(milliseconds: 390));
      await tester.pump();
      expect(round, findsNothing);
      await tester.pump(hold - const Duration(milliseconds: 390));
      await rig.run(settle);
      expect(round, findsOneWidget);
      await press.up();
      await rig.run(settle);
      expect(round, findsOneWidget);
      expect(rig.record.value.phase, isA<RecordPhase$Idle>());
      await tester.tap(round);
      await rig.run(settle);
      expect(rig.record.value.kind, RecordKind.round);
    });
  }

  testWidgets('a held press slides over the row and lifted there takes it', (
    tester,
  ) async {
    final rig = await pump(tester);
    final press = await tester.startGesture(rig.middle);
    await tester.pump(hold);
    await rig.run(settle);
    await press.moveTo(tester.getCenter(round));
    await tester.pump();
    await press.up();
    await rig.run(settle);
    expect(round, findsNothing);
    expect(rig.record.value.kind, RecordKind.round);
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
  });

  testWidgets('a burst of requests opens one menu', (tester) async {
    final rig = await pump(tester);
    for (var i = 0; i < 6; i++) {
      await rig.click(buttons: kSecondaryButton);
    }
    await rig.run(settle);
    expect(round.evaluate().length, lessThanOrEqualTo(1));
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
  });

  testWidgets('it goes as something is recorded, and with the button', (
    tester,
  ) async {
    final rig = await pump(tester);
    await secondary(rig);
    rig.record.activate();
    await rig.run(settle);
    expect(rig.record.value.isRecording, isTrue);
    expect(round, findsNothing);
    rig.record.tap(RecordButton.cancel);
    await rig.run(settle);
    await secondary(rig);
    expect(round, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(settle);
    expect(round, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a control that is held to record has none', (tester) async {
    final rig = await pump(
      tester,
      forms: ChatRecordForms.of(SoundPlatform.desktop),
      policy: ChatRecordPolicy.desktop,
    );
    await secondary(rig);
    expect(round, findsNothing);
    await rig.run(const Duration(seconds: 3));
  });

  testWidgets('a host gives it rows and a look', (tester) async {
    final rig = await pump(
      tester,
      look: const ChromeMenuLook.glass(),
      entries: (context, skin) => [
        ...ChatRecordKindMenu.entriesOf(context, skin),
        ChromeMenuEntry.action(id: 'own', label: 'Own', onSelected: () {}),
      ],
    );
    await secondary(rig);
    expect(round, findsOneWidget);
    expect(find.text('Own'), findsOneWidget);
    await tester.tap(round);
    await rig.run(settle);
    expect(rig.record.value.kind, RecordKind.round);
  });

  testWidgets('or a chooser of its own', (tester) async {
    final asked = <Rect>[];
    final rig = await pump(
      tester,
      present: (context, skin, anchor) => asked.add(anchor),
    );
    await secondary(rig);
    expect(round, findsNothing);
    expect(asked.single.center, rig.middle);
  });
}
