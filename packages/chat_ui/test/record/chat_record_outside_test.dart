/// A press on the chat beside a recording: whether it asks to throw the
/// recording away, and what it leaves alone.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import 'chat_record_round_rig.dart';
import 'chat_record_skin_rig.dart';

void main() {
  const mouse = PointerDeviceKind.mouse;
  const touch = PointerDeviceKind.touch;
  const settle = Duration(milliseconds: 600);
  const second = Duration(seconds: 1);
  final strings = ChromeStringsPresets.english.record!;
  final confirm = find.byKey(const ValueKey('chrome-alert-confirm'));
  final cancel = find.byKey(const ValueKey('chrome-alert-cancel'));

  const styles = {
    SoundPlatform.android: ChatRecordStyle.android,
    SoundPlatform.ios: ChatRecordStyle.ios,
    SoundPlatform.desktop: ChatRecordStyle.desktop,
    SoundPlatform.web: ChatRecordStyle.web,
  };

  late List<int> rows;
  late List<ChatRecordQuestion> asked;
  late ScrollController scroll;
  setUp(() {
    rows = [];
    asked = [];
    scroll = ScrollController();
  });
  tearDown(() => scroll.dispose());

  // A chat of rows that can be tapped and scrolled, with the control.
  Future<SkinRig> pump(
    WidgetTester tester, {
    SoundPlatform platform = SoundPlatform.web,
    ChatRecordPolicy? policy,
    Future<bool> Function(SkinRig rig, ChatRecordQuestion question)? answer,
  }) async {
    late final SkinRig rig;
    return rig = await SkinRig.pump(
      tester,
      style: styles[platform]!,
      policy: policy ?? ChatRecordPolicy.of(platform),
      input: ChromeInputClass.mouse,
      confirm: (question) async {
        asked.add(question);
        return await answer?.call(rig, question) ?? false;
      },
      chat: (_) => ListView.builder(
        controller: scroll,
        itemExtent: 60,
        itemCount: 40,
        itemBuilder: (_, index) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => rows.add(index),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }

  Future<bool> alert(SkinRig rig, ChatRecordQuestion question) =>
      ChatRecordAlert.ask(
        rig.tester.element(find.byType(RigButton)),
        question,
        kind: rig.record.value.kind,
        isWaiting: rig.record.value.phase is RecordPhase$Preview,
      );

  Future<void> locked(SkinRig rig) async {
    rig.record.activate();
    await rig.tester.pump();
    await rig.run(second);
    expect(rig.record.value.phase, isA<RecordPhase$RecordingLocked>());
  }

  Future<void> waits(SkinRig rig) async {
    await locked(rig);
    rig.skin.pause();
    await rig.tester.pump();
    await rig.run(second);
    expect(rig.record.value.phase, isA<RecordPhase$Preview>());
  }

  const row = Offset(100, 90);

  group('V-10 R-38 B-89: who asks', () {
    for (final platform in SoundPlatform.values) {
      for (final kind in const [mouse, touch]) {
        for (final (name, reach) in [('records', locked), ('waits', waits)]) {
          testWidgets('${platform.name}, ${kind.name}, while it $name', (
            tester,
          ) async {
            final rig = await pump(tester, platform: platform);
            await reach(rig);
            await tester.tapAt(row, kind: kind);
            await tester.pump();
            final asks = platform == SoundPlatform.web;
            expect(asked, asks ? [ChatRecordQuestion.discard] : isEmpty);
            expect(rows, asks ? isEmpty : [1]);
            rig.stop();
          });
        }
      }
    }

    testWidgets('a host turns it on where it is off, and off where it is on', (
      tester,
    ) async {
      var rig = await pump(
        tester,
        platform: SoundPlatform.android,
        policy: ChatRecordPolicy.android.copyWith(asksOnPressOutside: true),
      );
      await locked(rig);
      await tester.tapAt(row);
      await tester.pump();
      expect(asked, [ChatRecordQuestion.discard]);
      expect(rows, isEmpty);
      rig.stop();
      await tester.pumpWidget(const SizedBox());
      asked.clear();

      rig = await pump(
        tester,
        policy: ChatRecordPolicy.web.copyWith(asksOnPressOutside: false),
      );
      await locked(rig);
      await tester.tapAt(row, kind: mouse);
      await tester.pump();
      expect(asked, isEmpty);
      expect(rows, [1]);
      rig.stop();
    });

    testWidgets('another finger does not ask while one holds the button', (
      tester,
    ) async {
      final rig = await pump(
        tester,
        platform: SoundPlatform.android,
        policy: ChatRecordPolicy.android.copyWith(asksOnPressOutside: true),
      );
      final press = await rig.hold();
      await tester.tapAt(row);
      await tester.pump();
      expect(asked, isEmpty);
      expect(rig.record.value.isRecording, isTrue);
      await press.up();
      await tester.pump();
      rig.stop();
    });

    testWidgets('nothing is asked with nothing recorded', (tester) async {
      await pump(tester);
      await tester.tapAt(row, kind: mouse);
      await tester.tapAt(row);
      await tester.pump();
      expect(asked, isEmpty);
      expect(rows, [1, 1]);
    });
  });

  testWidgets('a mouse asks as it is pressed, whichever button', (
    tester,
  ) async {
    final rig = await pump(tester);
    await locked(rig);
    for (final buttons in const [kPrimaryButton, kSecondaryButton]) {
      asked.clear();
      final press = await tester.startGesture(
        row,
        kind: mouse,
        buttons: buttons,
      );
      await tester.pump();
      expect(asked, [ChatRecordQuestion.discard], reason: '$buttons');
      await press.up();
      await tester.pump();
      expect(asked, hasLength(1));
      expect(rows, isEmpty);
    }
    rig.stop();
  });

  testWidgets('the chat still scrolls: by a finger and by the wheel', (
    tester,
  ) async {
    final rig = await pump(tester);
    await locked(rig);
    await tester.dragFrom(const Offset(100, 300), const Offset(0, -120));
    await tester.pump();
    final dragged = scroll.offset;
    expect(dragged, greaterThan(50));
    await tester.sendEventToBinding(
      const PointerScrollEvent(
        position: Offset(100, 200),
        scrollDelta: Offset(0, 40),
      ),
    );
    await tester.pump();
    expect(scroll.offset, greaterThan(dragged));
    expect(asked, isEmpty);
    expect(rig.record.value.isRecording, isTrue);
    rig.stop();
  });

  testWidgets('the composer is not outside, its edges neither', (tester) async {
    final rig = await pump(tester);
    await locked(rig);
    final composer = tester.getRect(find.byType(ChatRecordInside));
    for (final at in [
      composer.topLeft + const Offset(2, 2),
      composer.bottomRight - const Offset(2, 2),
      composer.center,
    ]) {
      await tester.tapAt(at, kind: mouse);
      await tester.tapAt(at);
      await tester.pump();
    }
    expect(asked, isEmpty);
    expect(rig.record.value.isRecording, isTrue);
    rig.stop();
  });

  testWidgets('a burst of presses asks once; a no records on, a yes throws '
      'it away', (tester) async {
    final rig = await pump(tester, answer: alert);
    await locked(rig);
    for (final answer in [cancel, confirm]) {
      asked.clear();
      for (var i = 0; i < 4; i++) {
        await tester.tapAt(row, kind: mouse);
      }
      await tester.pump();
      await tester.pump(settle);
      expect(asked, hasLength(1));
      expect(find.text(strings.discardVoiceTitle), findsOneWidget);
      expect(find.text(strings.discardVoiceText), findsOneWidget);
      expectChromeText(tester);
      expect(rig.record.value.isRecording, isTrue);
      await tester.tap(answer);
      await tester.pump();
      await rig.run(settle);
      expect(rig.record.value.isRecording, answer == cancel);
    }
    expect(rows, isEmpty);
    expect(rig.sent, isEmpty);
    // Free again.
    await rig.run(second);
    await tester.tapAt(row, kind: mouse);
    expect(rows, [1]);
  });

  testWidgets('a round video: its picture and the buttons of the camera are '
      'not outside, the dark chat is', (tester) async {
    final rig = await RoundRig.pump(
      tester,
      style: ChatRecordStyle.web,
      policy: ChatRecordPolicy.web,
      confirm: (question) async {
        asked.add(question);
        return false;
      },
    );
    await rig.lock();
    await tester.tapAt(
      tester.getCenter(find.byKey(ChatRecordRound.pictureKey)),
      kind: mouse,
    );
    await tester.pump();
    expect(asked, isEmpty);
    if (find.byKey(ChatRecordRound.switchKey).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(ChatRecordRound.switchKey));
      await tester.pump();
      expect(rig.switches, 1);
      expect(asked, isEmpty);
    }
    rig.taps.clear();
    await tester.tapAt(const Offset(6, 6), kind: mouse);
    await tester.pump();
    expect(asked, [ChatRecordQuestion.discard]);
    expect(rig.taps, isEmpty);
  });

  testWidgets('with no control it is its child', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: ChatRecordOutside(
          controller: null,
          child: ChatRecordInside(controller: null, child: Text('chat')),
        ),
      ),
    );
    expect(find.text('chat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
