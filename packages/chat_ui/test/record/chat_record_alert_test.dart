/// The questions of a record control in the chrome's alert.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import 'chat_record_skin_rig.dart';

void main() {
  final strings = ChromeStringsPresets.english.record!;
  const settle = Duration(milliseconds: 600);
  final confirm = find.byKey(const ValueKey('chrome-alert-confirm'));
  final cancel = find.byKey(const ValueKey('chrome-alert-cancel'));

  // A control whose questions are asked with the stock alert.
  Future<SkinRig> pump(WidgetTester tester, {RecordKind? kind}) async {
    late final SkinRig rig;
    return rig = await SkinRig.pump(
      tester,
      confirm: (question) => ChatRecordAlert.ask(
        tester.element(find.byType(RigButton)),
        question,
        kind: kind ?? rig.record.value.kind,
      ),
    );
  }

  testWidgets('leaving asks once, whatever is tapped, and a no records on', (
    tester,
  ) async {
    final rig = await pump(tester);
    await rig.lock();
    rig.session.onLeave = RecordLeave.asksToDiscard;
    for (var i = 0; i < 4; i++) {
      rig.record.letGo().ignore();
    }
    await tester.pump();
    await tester.pump(settle);
    expect(find.byType(ChromeAlert), findsOneWidget);
    expect(find.text(strings.discardVoiceTitle), findsOneWidget);
    expect(find.text(strings.discardVoiceText), findsOneWidget);
    await tester.tap(cancel);
    await tester.pump();
    await tester.pump(settle);
    expect(find.byType(ChromeAlert), findsNothing);
    expect(rig.record.value.isRecording, isTrue);
    rig.stop();
  });

  testWidgets('each question has its words and its answers', (tester) async {
    await pump(tester);
    for (final (question, kind, title, word) in [
      (
        ChatRecordQuestion.discard,
        RecordKind.round,
        strings.discardRoundTitle,
        strings.discard,
      ),
      (
        ChatRecordQuestion.pause,
        RecordKind.voice,
        strings.stopTitle,
        strings.stop,
      ),
      (
        ChatRecordQuestion.trim,
        RecordKind.voice,
        strings.trimTitle,
        strings.trimConfirm,
      ),
    ]) {
      for (final answer in [confirm, cancel]) {
        bool? said;
        ChatRecordAlert.ask(
          tester.element(find.byType(RigButton)),
          question,
          kind: kind,
        ).then((value) => said = value).ignore();
        await tester.pump();
        await tester.pump(settle);
        expectChromeText(tester);
        expect(find.text(title), findsOneWidget);
        expect(
          find.descendant(of: confirm, matching: find.text(word)),
          findsOneWidget,
        );
        await tester.tap(answer);
        await tester.pump();
        await tester.pump(settle);
        expect(said, answer == confirm, reason: title);
      }
    }
  });

  testWidgets('a take that waits is asked about in its own words', (
    tester,
  ) async {
    await pump(tester);
    for (final (kind, isWaiting, text) in [
      (RecordKind.voice, false, strings.discardVoiceText),
      (RecordKind.voice, true, strings.discardVoiceTakeText),
      (RecordKind.round, false, strings.discardRoundText),
      (RecordKind.round, true, strings.discardRoundTakeText),
    ]) {
      ChatRecordAlert.ask(
        tester.element(find.byType(RigButton)),
        ChatRecordQuestion.discard,
        kind: kind,
        isWaiting: isWaiting,
      ).ignore();
      await tester.pump();
      await tester.pump(settle);
      expect(find.text(text), findsOneWidget, reason: '$kind $isWaiting');
      await tester.tap(cancel);
      await tester.pump();
      await tester.pump(settle);
    }
  });
}
