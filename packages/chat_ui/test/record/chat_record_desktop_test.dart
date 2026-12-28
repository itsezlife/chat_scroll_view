/// The control held with a mouse: let go inside to send and outside to cancel,
/// up to lock.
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
  final tokens = RecordTokens.fromPalette(const ChromePalette.light());
  const second = Duration(seconds: 1);

  Future<SkinRig> pump(
    WidgetTester tester, {
    ChatRecordStyle style = ChatRecordStyle.desktop,
    ChatRecordPartBuilder? hintBuilder,
    RecordSkinPolicy hints = const RecordSkinPolicy(),
  }) => SkinRig.pump(
    tester,
    style: style,
    policy: ChatRecordPolicy.desktop,
    input: ChromeInputClass.mouse,
    size: const Size(800, 500),
    hints: hints,
    hintBuilder: hintBuilder,
  );

  Color? hintColor(WidgetTester tester) =>
      tester.widget<Text>(find.text(strings.releaseToSend)).style?.color;

  testWidgets('R-29: let go over the button or over the bar, it is sent', (
    tester,
  ) async {
    final rig = await pump(tester);
    for (final way in const [Offset.zero, Offset(-300, 0)]) {
      final press = await rig.holdMouse();
      expect(rig.record.value.phase, isA<RecordPhase$RecordingHeld>());
      expect(find.text(strings.releaseToSend), findsOneWidget);
      if (way != Offset.zero) await rig.slide(press, way);
      expect(rig.skin.moment.isOutside, isFalse);
      await press.up();
      await rig.run(second);
      expect(find.byKey(SkinRig.field), findsOneWidget);
    }
    expect(rig.sent, hasLength(2));
  });

  testWidgets('R-30, R-31: outside of both the words and the circle warn, '
      'back inside they do not, and let go there it is thrown away', (
    tester,
  ) async {
    final rig = await pump(tester);
    final press = await rig.holdMouse();
    expect(hintColor(tester), tokens.hint);
    await rig.slide(press, const Offset(-200, -110));
    expect(rig.record.value.isRecording, isTrue);
    expect(hintColor(tester), tokens.cancel);
    expect(
      RecordCircleFrame.at(rig.skin.moment, rig.skin.style).isOutside,
      isTrue,
    );
    await rig.slide(press, const Offset(0, 110));
    expect(hintColor(tester), tokens.hint);
    expect(rig.skin.moment.isOutside, isFalse);
    await rig.slide(press, const Offset(0, -110));
    await press.up();
    await rig.run(second);
    expect(rig.sent, isEmpty);
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
  });

  test('R-30: outside the words stay as they are, and so do the waves', () {
    const style = ChatRecordStyle.desktop;
    for (final cancel in const [0.0, 0.5, 1.0]) {
      final moment = RecordMoment(
        age: second,
        cancel: cancel,
        isOutside: cancel == 1,
        rowWidth: 700,
      );
      expect(
        RecordHintFrame.at(
          moment,
          style,
          room: 600,
          hintWidth: 200,
          cancelWidth: 40,
        ).hintAlpha,
        1,
        reason: '$cancel',
      );
      expect(RecordCircleFrame.at(moment, style).waveScale, 1);
      expect(RecordCircleFrame.at(moment, style).centre, Offset.zero);
    }
  });

  group('R-32: the lock', () {
    test('it is a pill of 40 that shortens as it is closed and goes down to '
        'be the pause', () {
      const style = ChatRecordStyle.desktop;
      RecordLockFrame at({double lift = 0, Duration? lockedFor}) =>
          RecordLockFrame.at(
            RecordMoment(
              age: second,
              lift: lift,
              lockedFor: lockedFor,
              rowWidth: 700,
            ),
            style,
            style.lock!,
          );
      for (final (frame, top, length) in [
        (at(), 141.0, 92.0),
        (at(lift: 0.5), 157.5, 66.0),
        (at(lift: 1), 174.0, 40.0),
        (at(lift: 1, lockedFor: Duration.zero), 174.0, 40.0),
        (at(lift: 1, lockedFor: second), 89.0, 40.0),
      ]) {
        expect(frame.pill.left, -20);
        expect(frame.pill.width, 40);
        expect(frame.pill.top, closeTo(-top, 0.01));
        expect(frame.pill.height, closeTo(length, 0.01));
      }
      // The glyph is at the top of the long pill, the arrow at its bottom.
      final held = at();
      expect(held.body.top - held.pill.top, closeTo(16, 0.01));
      expect(held.chevronY, closeTo(held.pill.bottom - 20, 0.01));
      final shut = at(lift: 1, lockedFor: second);
      expect(shut.body.center.dy, closeTo(shut.pill.center.dy, 0.01));
    });

    final half = ChatRecordStyle.desktop.lock!.breath ~/ 2;

    test('it breathes a third of its way up and back', () {
      const lock = RecordLockSpec(
        breathLift: 0.35,
        breath: Duration(seconds: 10),
      );
      for (final (lift, seconds, expected) in const [
        (0.0, 0.0, 0.0),
        (0.0, 2.5, 0.175),
        (0.0, 5.0, 0.35),
        (0.0, 7.5, 0.175),
        (0.0, 10.0, 0.0),
        (0.1, 0.0, 0.1),
        (0.1, 2.5, 0.225),
        (0.1, 5.0, 0.35),
      ]) {
        expect(
          lock.breathAt(lift, second * seconds),
          closeTo(expected, 1e-9),
          reason: '$lift after $seconds s',
        );
      }
      expect(const RecordLockSpec().breathAt(0.2, second * 5), 0.2);
      expect(ChatRecordStyle.desktop.lock!.breathLift, 0.35);
      expect(ChatRecordStyle.android.lock!.breathLift, 0);
      expect(ChatRecordStyle.ios.lock!.breathLift, 0);
    });

    testWidgets('it breathes until the mouse takes it further, and again '
        'once it is let down', (tester) async {
      final rig = await pump(tester);
      final press = await rig.holdMouse();
      await rig.run(half - const Duration(milliseconds: 300));
      expect(rig.skin.moment.lift, closeTo(0.35, 0.01));
      await rig.slide(press, const Offset(0, -80));
      expect(rig.skin.moment.lift, closeTo(80 / 133, 0.001));
      await rig.slide(press, const Offset(0, 60));
      expect(rig.skin.moment.lift, closeTo(20 / 133, 0.001));
      await rig.run(half);
      expect(
        rig.skin.moment.lift,
        closeTo(20 / 133, 0.001),
        reason: 'the mouse has it',
      );
      await rig.slide(press, const Offset(0, 20));
      await rig.run(half ~/ 2);
      expect(rig.skin.moment.lift, inInclusiveRange(0.1, 0.25));
      await press.up();
      await rig.run(second);
    });

    testWidgets('it shuts at its height, and is the pause then', (
      tester,
    ) async {
      final rig = await pump(tester);
      final press = await rig.holdMouse();
      await rig.slide(press, const Offset(0, -120));
      expect(rig.record.value.phase, isA<RecordPhase$RecordingHeld>());
      await rig.slide(press, const Offset(0, -14));
      expect(rig.record.value.phase, isA<RecordPhase$RecordingLocked>());
      await press.up();
      await rig.run(second);
      expect(rig.record.value.isRecording, isTrue);
      final frame = RecordLockFrame.at(
        rig.skin.moment,
        rig.skin.style,
        rig.skin.style.lock!,
      );
      expect(frame.isPause, isTrue);
      // R-36.
      await tester.tapAt(rig.middle + frame.pill.center);
      await rig.run(second);
      expect(rig.record.value.phase, isA<RecordPhase$Preview>());
      expect(find.byType(ChatRecordPreview), findsOneWidget);
      rig.stop();
    });
  });

  testWidgets('R-33: a press that the system takes away does not lose it', (
    tester,
  ) async {
    final rig = await pump(tester);
    final press = await rig.holdMouse();
    await press.cancel();
    await rig.run(second);
    expect(rig.record.value.isRecording, isTrue);
    rig.stop();
  });

  testWidgets('R-34, R-35: locked, a click on the button sends and the cancel '
      'action throws it away', (tester) async {
    final rig = await pump(tester);
    for (final cancels in [false, true]) {
      final press = await rig.holdMouse();
      await rig.slide(press, const Offset(0, -140));
      await press.up();
      await rig.run(second);
      if (cancels) {
        await tester.tap(find.text(strings.cancel));
      } else {
        await rig.click();
      }
      await rig.run(second);
      expect(rig.record.value.phase, isA<RecordPhase$Idle>());
      expect(rig.sent, hasLength(1));
    }
  });

  testWidgets('a host\'s own words and lock take the stock ones\' place', (
    tester,
  ) async {
    final rig = await pump(
      tester,
      style: ChatRecordStyle.desktop.copyWith(
        lock: ChatRecordStyle.desktop.lock!.copyWith(breathLift: 0),
      ),
      hintBuilder: (_, _) => const Text('Let go'),
    );
    final press = await rig.holdMouse();
    await rig.run(second * 5);
    expect(rig.skin.moment.lift, 0);
    expect(find.text('Let go'), findsOneWidget);
    expect(find.text(strings.releaseToSend), findsNothing);
    await press.up();
    await rig.run(second);
  });
}
