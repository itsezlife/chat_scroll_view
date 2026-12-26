/// The stock record control on a page: where it is, what a tap does, how it
/// leaves, and that a host replaces every part of it.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/src/record/skin/record_painters.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_baseline/golden_baseline.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'chat_record_skin_rig.dart';

void main() {
  useGoldenBaselines('test/record/chat_record_skin_test.dart');

  final cancel = find.text('Cancel');
  final hint = find.text('Slide to cancel');
  final pause = find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.label == 'Pause',
  );

  Future<void> burst(WidgetTester tester, Offset at) async {
    for (var i = 0; i < 6; i++) {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  group('where it is', () {
    testWidgets('the row and the button measure', (tester) async {
      final rig = await SkinRig.pump(tester);
      expect(find.byKey(SkinRig.field), findsOneWidget);
      final press = await rig.hold();
      expect(find.byKey(SkinRig.field), findsNothing);
      final row = tester.getRect(find.byType(ChatRecordRow));
      expect(row.height, 44);
      expect(rig.skin.dotPlace, Offset(row.left + 27 - rig.middle.dx, 0));
      expect(rig.record.layout.rowWidth, rig.middle.dx + 22 - row.left);
      await press.up();
      await rig.run(const Duration(seconds: 1));
      expect(find.byKey(SkinRig.field), findsOneWidget);
    });

    testWidgets('from right to left all of it is on the other side', (
      tester,
    ) async {
      final rig = await SkinRig.pump(tester, direction: TextDirection.rtl);
      final press = await rig.hold();
      expect(rig.middle.dx, lessThan(100));
      expect(rig.skin.dotPlace!.dx, lessThan(-200));
      await rig.slide(press, const Offset(70, 0));
      await rig.run(const Duration(milliseconds: 100));
      expect(rig.skin.moment.cancel, greaterThan(0.3));
      await rig.slide(press, const Offset(90, 0));
      await rig.run(const Duration(seconds: 3));
      expect(rig.sent, isEmpty);
      expect(rig.skin.moment.isShown, isFalse);
    });

    testWidgets('its text is the chrome text', (tester) async {
      final rig = await SkinRig.pump(tester);
      await rig.lock();
      expectChromeText(tester, within: find.byType(ChatRecordRow));
      expectChromeText(tester);
      rig.skin.dispose();
    });
  });

  testWidgets('a dictation has the control of a recording: the row, the '
      'circle, cancel and pause', (tester) async {
    final sink = FakeRecordTextSink();
    final rig = await SkinRig.pump(
      tester,
      speech: RecordSpeech(
        recogniser: FakeRecordRecogniser(),
        sink: sink,
        accessFor: (_) => RecordSpeechAccess.insteadOfVoice,
      ),
    );
    final press = await rig.hold();
    expect(rig.record.value.phase, isA<RecordPhase$DictatingHeld>());
    expect(find.byType(ChatRecordRow), findsOneWidget);
    expect(rig.skin.moment.isShown, isTrue);
    await press.up();
    await rig.run(const Duration(seconds: 1));
    expect(find.byKey(SkinRig.field), findsOneWidget);

    await rig.lock();
    expect(rig.record.value.phase, isA<RecordPhase$DictatingLocked>());
    expect(cancel, findsOneWidget);
    await tester.tap(cancel);
    await rig.run(const Duration(seconds: 1));
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    expect(sink.sent, isEmpty);
    rig.skin.dispose();
  });

  group('a tap', () {
    testWidgets('a burst on the locked button sends once', (tester) async {
      final rig = await SkinRig.pump(tester);
      await rig.lock();
      expect(rig.skin.moment.isLocked, isTrue);
      // On the circle, past the composer's own button.
      await burst(tester, rig.middle - const Offset(0, 34));
      await rig.run(const Duration(seconds: 2));
      expect(rig.sent, ['chat']);
      expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    });

    testWidgets('a burst on the button itself sends once', (tester) async {
      final rig = await SkinRig.pump(tester);
      await rig.lock();
      await burst(tester, rig.middle);
      await rig.run(const Duration(seconds: 2));
      expect(rig.sent, ['chat']);
      expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    });

    testWidgets('a burst on cancel cancels once and starts nothing', (
      tester,
    ) async {
      final rig = await SkinRig.pump(tester);
      await rig.lock();
      expect(cancel, findsOneWidget);
      await burst(tester, tester.getCenter(cancel));
      expect(rig.record.value.phase, isA<RecordPhase$Idle>());
      await rig.run(const Duration(seconds: 2));
      expect(rig.sent, isEmpty);
      expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    });

    testWidgets('a held recording has no cancel to tap', (tester) async {
      final rig = await SkinRig.pump(tester);
      final press = await rig.hold();
      rig.skin
        ..cancel()
        ..pause();
      expect(rig.record.value.phase, isA<RecordPhase$RecordingHeld>());
      expect(pause, findsNothing);
      await press.up();
      await rig.run(const Duration(seconds: 1));
    });

    testWidgets('the settled lock pauses', (tester) async {
      final semantics = tester.ensureSemantics();
      final rig = await SkinRig.pump(tester);
      await rig.lock();
      expect(tester.getCenter(pause), rig.middle - const Offset(0, 78));
      await tester.tap(pause);
      await rig.run(const Duration(milliseconds: 500));
      expect(rig.record.value.isRecording, isFalse);
      expect(rig.sent, isEmpty);
      rig.stop();
      semantics.dispose();
    });
  });

  group('before it records', () {
    Future<TestGesture> press(SkinRig rig) async {
      rig.session.holdsStart = true;
      final press = await rig.tester.startGesture(rig.middle);
      await rig.tester.pump(const Duration(milliseconds: 160));
      await rig.tester.pump();
      return press;
    }

    testWidgets('TB-02 it is there at once, and its time stands', (
      tester,
    ) async {
      final rig = await SkinRig.pump(tester);
      await press(rig);
      expect(rig.record.value.phase, isA<RecordPhase$Starting>());
      expect(rig.skin.moment.isShown, isTrue);
      expect(rig.skin.panel.value, ChatRecordPanel.recording);
      await rig.run(const Duration(milliseconds: 300));
      expect(rig.skin.time, '0:00,0');
      expect(RecordCircleFrame.at(rig.skin.moment, rig.skin.style).radius, 41);
      final age = rig.skin.moment.age;
      rig.session.open();
      await tester.pump(const Duration(milliseconds: 16));
      expect(rig.record.value.phase, isA<RecordPhase$RecordingHeld>());
      expect(rig.skin.moment.age, greaterThanOrEqualTo(age), reason: 'one');
      rig.stop();
    });

    testWidgets('TB-03 it locks at once', (tester) async {
      final rig = await SkinRig.pump(tester);
      final finger = await press(rig);
      await rig.slide(finger, const Offset(0, -80));
      expect(rig.record.value.phase, isA<RecordPhase$Starting>());
      expect(rig.skin.moment.isLocked, isTrue);
      await finger.up();
      await rig.run(const Duration(milliseconds: 500));
      final since = rig.skin.moment.lockedFor!;
      rig.session.open();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(rig.record.value.phase, isA<RecordPhase$RecordingLocked>());
      expect(rig.skin.moment.lockedFor, greaterThan(since), reason: 'once');
      rig.stop();
    });

    testWidgets('TB-10 TB-11 TB-12 it is not there before the access is', (
      tester,
    ) async {
      final rig = await SkinRig.pump(tester);
      final rules = Completer<bool>();
      rig.session
        ..rules = RecordRules(mayStart: (ownerKey, kind) => rules.future)
        ..asksNext = true;
      await press(rig);
      void isGone(RecordStartStep step) {
        final phase = rig.record.value.phase as RecordPhase$Starting;
        expect(phase.step, step);
        expect(rig.skin.moment.isShown, isFalse, reason: step.name);
        expect(rig.skin.panel.value, ChatRecordPanel.none, reason: step.name);
        expect(find.byKey(SkinRig.field), findsOneWidget, reason: step.name);
      }

      await rig.run(const Duration(milliseconds: 300));
      isGone(RecordStartStep.checking);
      rules.complete(true);
      await rig.run(const Duration(milliseconds: 300));
      isGone(RecordStartStep.asking);
      rig.session.answer(allowed: true);
      await tester.pump();
      expect(rig.record.value.phase, isA<RecordPhase$Starting>());
      expect(rig.skin.moment.isShown, isTrue);
      expect(rig.skin.panel.value, ChatRecordPanel.recording);
      rig.stop();
    });

    testWidgets('a look may wait until it records', (tester) async {
      for (final style in [
        ChatRecordStyle.android.copyWith(comesAtStart: false),
        ChatRecordStyle.ios,
        ChatRecordStyle.desktop,
        ChatRecordStyle.web,
      ]) {
        final rig = await SkinRig.pump(tester, style: style);
        await press(rig);
        expect(rig.record.value.phase, isA<RecordPhase$Starting>());
        expect(rig.skin.moment.isShown, isFalse);
        expect(rig.skin.panel.value, ChatRecordPanel.none);
      }
    });
  });

  group('leaving', () {
    testWidgets('sent, the row is held for its way out', (tester) async {
      final rig = await SkinRig.pump(tester);
      final press = await rig.hold();
      await press.up();
      await tester.pump(const Duration(milliseconds: 16));
      expect(rig.skin.moment.leaving, RecordLeaving.sent);
      expect(rig.skin.panel.value, ChatRecordPanel.recording);
      await rig.run(const Duration(milliseconds: 200));
      expect(rig.skin.panel.value, ChatRecordPanel.none);
      expect(rig.skin.moment.isShown, isTrue);
      await rig.run(const Duration(milliseconds: 600));
      expect(rig.skin.moment.isShown, isFalse);
      // At rest nothing asks for a frame.
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('cancelled by a slide, it crumbles into the bin', (
      tester,
    ) async {
      final rig = await SkinRig.pump(tester);
      final press = await rig.hold();
      await rig.slide(press, const Offset(-160, 0));
      await press.up();
      await tester.pump(const Duration(milliseconds: 16));
      expect(rig.skin.moment.leaving, RecordLeaving.cancelled);
      expect(rig.skin.dust, isNotNull);
      expect(rig.skin.dust!.throwSpeed, lessThan(-150));
      expect(rig.skin.panel.value, ChatRecordPanel.recording);
      await rig.run(const Duration(seconds: 2));
      expect(rig.skin.dust, isNull);
      expect(rig.skin.moment.isShown, isFalse);
      expect(rig.sent, isEmpty);
    });

    testWidgets('TB-04 let go before it records, it is taken back', (
      tester,
    ) async {
      final rig = await SkinRig.pump(tester);
      rig.session.holdsStart = true;
      final press = await tester.startGesture(rig.middle);
      await tester.pump(const Duration(milliseconds: 160));
      await tester.pump();
      await rig.run(const Duration(milliseconds: 500));
      await press.up();
      expect(rig.skin.moment.leaving, RecordLeaving.takenBack);
      expect(rig.skin.dust, isNull);
      expect(rig.skin.panel.value, ChatRecordPanel.recording);
      await rig.run(const Duration(milliseconds: 80));
      expect(rig.skin.panel.value, ChatRecordPanel.none);
      expect(rig.skin.moment.isShown, isTrue);
      // Its row is gone, what is left of the dot is not.
      final dot = RecordRowFrame.at(rig.skin.moment, rig.skin.style);
      expect(dot.dotRadius, greaterThan(1));
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is RecordLeavePainter,
        ),
        paints
          ..circle(radius: dot.glowRadius)
          ..circle(radius: dot.dotRadius),
      );
      await rig.run(const Duration(milliseconds: 80));
      expect(rig.skin.moment.isShown, isFalse);
      expect(rig.sent, isEmpty);
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('TB-05 TB-06 let go under the shortest too', (tester) async {
      final rig = await SkinRig.pump(
        tester,
        minimum: const Duration(milliseconds: 700),
      );
      final press = await rig.tester.startGesture(rig.middle);
      await tester.pump(const Duration(milliseconds: 160));
      await tester.pump();
      await rig.run(const Duration(milliseconds: 600));
      expect(rig.skin.elapsed, greaterThan(const Duration(milliseconds: 300)));
      await press.up();
      expect(rig.skin.moment.leaving, RecordLeaving.takenBack);
      rig.stop();
    });

    testWidgets('TB-07 TB-08 cancelled, it is taken back while it still comes '
        'in, and thrown away later', (tester) async {
      Future<RecordLeaving?> cancelledAfter(
        int milliseconds, {
        ChatRecordStyle style = ChatRecordStyle.android,
      }) async {
        final rig = await SkinRig.pump(tester, style: style);
        rig.record.activate();
        await tester.pump();
        await tester.pump();
        rig.skin.advance(
          Duration(milliseconds: milliseconds) - rig.skin.moment.age,
        );
        rig.skin.cancel();
        final how = rig.skin.moment.leaving;
        rig.stop();
        return how;
      }

      expect(await cancelledAfter(299), RecordLeaving.takenBack);
      expect(await cancelledAfter(300), RecordLeaving.cancelled);
      const android = ChatRecordStyle.android;
      final own = android.copyWith(
        motion: android.motion.copyWith(
          takesBackWithin: const Duration(milliseconds: 100),
        ),
      );
      expect(await cancelledAfter(100, style: own), RecordLeaving.cancelled);
      final never = android.copyWith(
        motion: android.motion.copyWith(takesBack: false),
      );
      expect(await cancelledAfter(20, style: never), RecordLeaving.cancelled);
      expect(
        await cancelledAfter(20, style: ChatRecordStyle.ios),
        RecordLeaving.cancelled,
      );
    });

    testWidgets('a new press takes over from a leave', (tester) async {
      final rig = await SkinRig.pump(tester);
      await rig.lock();
      rig.skin.cancel();
      await rig.run(const Duration(milliseconds: 160));
      final press = await rig.hold();
      expect(rig.record.value.phase, isA<RecordPhase$RecordingHeld>());
      expect(rig.skin.moment.leaving, isNull);
      expect(rig.skin.dust, isNull);
      expect(rig.skin.panel.value, ChatRecordPanel.recording);
      await press.up();
      await rig.run(const Duration(seconds: 1));
    });

    testWidgets('without motion there are only its ends', (tester) async {
      final rig = await SkinRig.pump(tester, speed: ChromeMotionSpeed.instant);
      final press = await tester.startGesture(rig.middle);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(rig.skin.moment.isShown, isTrue);
      expect(RecordCircleFrame.at(rig.skin.moment, rig.skin.style).radius, 41);
      await rig.slide(press, const Offset(-200, 0));
      await press.up();
      await tester.pump();
      expect(rig.skin.moment.isShown, isFalse);
      expect(rig.skin.dust, isNull);
      expect(rig.skin.panel.value, ChatRecordPanel.none);
    });
  });

  group('a host replaces', () {
    testWidgets('the colours', (tester) async {
      const theme = ChromePalette.light();
      final data = ChromeThemeData.fromPalette(theme);
      const mark = Color(0xFF00AA55);
      final rig = await SkinRig.pump(
        tester,
        theme: data.copyWith(record: data.record.copyWith(cancel: mark)),
      );
      await rig.lock();
      expect(tester.widget<Text>(cancel).style!.color, mark);
      rig.skin.dispose();
    });

    testWidgets('sizes and motion, also of one under way', (tester) async {
      final rig = await SkinRig.pump(tester);
      await rig.lock();
      const stock = ChatRecordStyle.android;
      rig.skin.style = stock.copyWith(
        withoutLock: true,
        circle: stock.circle.copyWith(radius: 30),
        row: stock.row.copyWith(cancelSize: 21),
      );
      await tester.pump();
      expect(pause, findsNothing);
      expect(tester.widget<Text>(cancel).style!.fontSize, 21);
      expect(
        RecordCircleFrame.at(rig.skin.moment, rig.skin.style).radius,
        lessThanOrEqualTo(30),
      );
      rig.skin.dispose();
    });

    testWidgets('any part, and the others stay', (tester) async {
      Widget part(String name) => Text(name);
      final rig = await SkinRig.pump(
        tester,
        dotBuilder: (context, skin) => part('dot'),
        timeBuilder: (context, skin) => part('time'),
        hintBuilder: (context, skin) => part('hint'),
        rowCancelBuilder: (context, skin) =>
            GestureDetector(onTap: skin.cancel, child: part('stop')),
        circleBuilder: (context, skin) => part('circle'),
        lockBuilder: (context, skin) => part('lock'),
        leaveBuilder: (context, skin) => part('gone'),
      );
      await rig.lock();
      for (final name in ['dot', 'time', 'hint', 'circle', 'lock', 'gone']) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      expect(hint, findsNothing);
      expect(cancel, findsNothing);
      await tester.tap(find.text('stop'));
      expect(rig.record.value.phase, isA<RecordPhase$Idle>());
      await rig.run(const Duration(seconds: 2));
    });

    testWidgets('the whole skin, over the same controller', (tester) async {
      final rig = await SkinRig.pump(tester);
      final record = rig.record;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              ChatRecordPressArea(
                controller: record,
                child: RigText(onPointer: record.onPointer),
              ),
              ValueListenableBuilder(
                valueListenable: record,
                builder: (context, state, _) => Text(state.panel.name),
              ),
            ],
          ),
        ),
      );
      expect(find.text('none'), findsOneWidget);
      final press = await tester.startGesture(
        tester.getCenter(find.text('REC')),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.text('recording'), findsOneWidget);
      await press.up();
      await tester.pump();
      expect(rig.sent, ['chat']);
      rig.skin.dispose();
    });
  });

  group('every preset', () {
    for (final platform in SoundPlatform.values) {
      testWidgets('${platform.name} runs through a recording', (tester) async {
        final rig = await SkinRig.pump(
          tester,
          style: ChatRecordStyle.of(platform),
        );
        await rig.lock();
        expect(tester.takeException(), isNull);
        final isBar = platform == SoundPlatform.web;
        expect(cancel, isBar ? findsNothing : findsOneWidget);
        rig.skin.cancel();
        await rig.run(const Duration(seconds: 2));
        expect(rig.skin.moment.isShown, isFalse);
        expect(find.byKey(SkinRig.field), findsOneWidget);
      });
    }
  });

  for (final name in ['held', 'locked']) {
    testWidgets('looks: $name', (tester) async {
      final rig = await SkinRig.pump(tester, size: const Size(384, 260));
      TestGesture? press;
      name == 'held' ? press = await rig.hold() : await rig.lock();
      await expectLater(
        find.byType(WidgetsApp),
        matchesGoldenFile('goldens/record_control_$name.png'),
      );
      await press?.up();
      rig.skin.dispose();
    });
  }
}

/// A button of a host that draws all by itself.
class RigText extends StatelessWidget {
  const RigText({required this.onPointer, super.key});

  final ValueChanged<PointerEvent> onPointer;

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: onPointer,
    onPointerMove: onPointer,
    onPointerUp: onPointer,
    onPointerCancel: onPointer,
    child: const Text('REC'),
  );
}
