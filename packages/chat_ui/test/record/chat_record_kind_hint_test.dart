/// The switch between a voice and a round video, and the hint it shows.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import 'chat_record_round_rig.dart';

void main() {
  final strings = ChromeStringsPresets.english.record!;

  Future<void> tap(RoundRig rig) async {
    await rig.tester.tapAt(rig.middle);
    await rig.tester.pump();
  }

  testWidgets('a tap switches the kind and tells what holding does now', (
    tester,
  ) async {
    final rig = await RoundRig.pump(tester, kind: RecordKind.voice);
    await tap(rig);
    await rig.run(360);
    expect(rig.record.value.kind, RecordKind.round);
    expect(find.text(strings.holdForRound), findsOneWidget);
    expectChromeText(tester);
    final box = tester.getRect(find.byType(ChromeTooltip));
    expect(box.right, closeTo(384 - 8, 0.5));
    expect(box.bottom, lessThan(rig.middle.dy - 20));
    await rig.run(2300);
    await rig.run(400);
    expect(find.byType(ChromeTooltip), findsNothing);
  });

  testWidgets('a burst of taps leaves one hint, with the last kind\'s words', (
    tester,
  ) async {
    final rig = await RoundRig.pump(tester, kind: RecordKind.voice);
    for (var i = 0; i < 7; i++) {
      await tap(rig);
      await rig.run(20);
    }
    await rig.run(400);
    expect(find.byType(ChromeTooltip), findsOneWidget);
    expect(
      find.text(switch (rig.record.value.kind) {
        RecordKind.voice => strings.holdForVoice,
        RecordKind.round => strings.holdForRound,
      }),
      findsOneWidget,
    );
    expect(rig.record.value.isRecording, isFalse);
    await rig.run(2800);
    expect(find.byType(ChromeTooltip), findsNothing);
  });

  testWidgets('with one kind there is nothing to switch to', (tester) async {
    final rig = await RoundRig.pump(tester, kinds: const {RecordKind.round});
    await tap(rig);
    await rig.run(400);
    expect(rig.record.value.kind, RecordKind.round);
    expect(find.text(strings.holdForRoundOnly), findsOneWidget);
  });

  testWidgets('it goes at a touch anywhere, and when it records', (
    tester,
  ) async {
    final rig = await RoundRig.pump(tester);
    await tap(rig);
    await rig.run(400);
    await tester.tapAt(const Offset(100, 100));
    expect(rig.skin.kindHint.value, isNull);
    // Most of it is gone at once, as it came.
    await rig.run(100);
    expect(
      tester
          .widget<Opacity>(
            find
                .ancestor(
                  of: find.byType(ChromeTooltip),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity,
      lessThan(0.3),
    );
    await rig.run(300);
    expect(find.byType(ChromeTooltip), findsNothing);

    await tap(rig);
    await rig.run(100);
    expect(rig.skin.kindHint.value, isNotNull);
    rig.record.activate();
    await tester.pump();
    expect(rig.skin.kindHint.value, isNull);
    await rig.run(400);
  });

  testWidgets('the kind is switched only while nothing is recorded', (
    tester,
  ) async {
    final rig = await RoundRig.pump(tester);
    expect(rig.record.value.offersKindSwitch, isTrue);
    rig.session.holdsStart = true;
    rig.record.activate();
    await tester.pump();
    void expectNone(String when) {
      expect(rig.record.value.offersKindSwitch, isFalse, reason: when);
      rig.record.switchKind(RecordKind.voice);
      expect(rig.record.value.kind, RecordKind.round, reason: when);
    }

    expectNone('starting');
    rig.session.open();
    await tester.pump();
    await tester.pump();
    await rig.run(2000);
    expectNone('recording');
    rig.session.pause();
    await tester.pump();
    expectNone('paused');
    rig.session.stopToPreview();
    await tester.pump();
    await tester.pump();
    expectNone('preview');
  });

  testWidgets('how often is the session\'s to say, and the host counts', (
    tester,
  ) async {
    final web = await RoundRig.pump(
      tester,
      style: ChatRecordStyle.web,
      policy: ChatRecordPolicy.web,
      hints: RecordSkinPolicies.web,
    );
    await tap(web);
    expect(web.skin.kindHint.value, isNull);

    final heard = <(RecordHint, int)>[];
    final rig = await RoundRig.pump(
      tester,
      hints: const RecordSkinPolicy(hints: {RecordHint.hold: 3}),
      hintsShown: (hint) => 2 + heard.length,
      onHintShown: (hint, times) => heard.add((hint, times)),
    );
    await tap(rig);
    expect(rig.skin.kindHint.value, RecordHint.hold);
    expect(heard, [(RecordHint.hold, 3)]);
    rig.skin.hideHint();
    await tap(rig);
    expect(rig.skin.kindHint.value, isNull);
    expect(heard.length, 1);
  });

  testWidgets('a host changes its measures, its time and its words', (
    tester,
  ) async {
    final rig = await RoundRig.pump(
      tester,
      style: ChatRecordStyle.android.copyWith(
        hint: ChatRecordStyle.android.hint.copyWith(
          side: 30,
          shows: const Duration(milliseconds: 600),
        ),
      ),
    );
    await tap(rig);
    await rig.run(500);
    expect(
      tester.getRect(find.byType(ChromeTooltip)).right,
      closeTo(384 - 30, 0.5),
    );
    await rig.run(500);
    expect(find.byType(ChromeTooltip), findsNothing);
  });

  testWidgets('from the right to the left it is at the other side', (
    tester,
  ) async {
    final rig = await RoundRig.pump(tester, direction: TextDirection.rtl);
    await tap(rig);
    await rig.run(400);
    expect(tester.getRect(find.byType(ChromeTooltip)).left, closeTo(8, 0.5));
  });

  testWidgets('a host draws its own', (tester) async {
    final rig = await RoundRig.pump(
      tester,
      kindHintBuilder: (context, skin) => const Text('mine'),
    );
    await tap(rig);
    await rig.run(100);
    expect(find.text('mine'), findsOneWidget);
    expect(find.byType(ChromeTooltip), findsNothing);
  });
}
