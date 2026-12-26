/// A recorded voice message as it waits to be sent: the drop it comes by, its
/// line, and the buttons over the record button.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'chat_record_skin_rig.dart';

void main() {
  final strip = find.byType(ChatRecordTrimStrip);
  final strings = ChromeStringsPresets.english.record!;
  Duration ms(int value) => Duration(milliseconds: value);
  Finder time(String text) => find.byWidgetPredicate(
    (widget) => widget is RecordRollText && widget.text == text,
  );
  const pause = Offset(0, -78);
  const once = Offset(0, -126);

  // Where a time of an eleven second take is on the screen.
  Offset at(SkinRig rig, double seconds, {double beside = 0}) {
    final rect = rig.tester.getRect(strip);
    return Offset(
      rect.left + 14 + (rect.width - 28) * seconds / 11 + beside,
      rect.center.dy,
    );
  }

  group('pausing', () {
    testWidgets('the circle parts into the send button and the line', (
      tester,
    ) async {
      final rig = await SkinRig.pump(tester);
      await rig.preview(settles: false);
      expect(rig.skin.panel.value, ChatRecordPanel.preview);
      expect(rig.skin.drop?.isApart, isFalse);
      // The row that recorded is still going.
      expect(find.byType(ChatRecordRow), findsOneWidget);
      await rig.run(ms(320));
      expect(rig.skin.drop?.isApart, isTrue);
      expect(find.byType(ChatRecordRow), findsNothing);
      await rig.run(ms(400));
      expect(rig.skin.drop, isNull);
      expect(rig.skin.moment.isShown, isFalse);
      final row = tester.getRect(find.byType(ChatRecordPreview));
      final line = tester.getRect(strip);
      expect(line.left - row.left, 45);
      expect(row.right - line.right, 5);
      expect(line.height, 32);
      expect(line.center.dy, closeTo(rig.middle.dy, 0.01));
      expectChromeText(tester);
    });

    testWidgets('a burst of taps on the pause pauses once', (tester) async {
      final rig = await SkinRig.pump(tester);
      await rig.preview(settles: false);
      for (var i = 0; i < 6; i++) {
        await tester.tapAt(rig.middle + pause);
        await tester.pump(ms(20));
      }
      expect(rig.record.value.phase, isA<RecordPhase$Preview>());
      await rig.run(ms(700));
      expect(rig.record.value.phase, isA<RecordPhase$Preview>());
    });

    testWidgets('a take kept from before is simply there', (tester) async {
      final store = FakeRecordTakeStore();
      final first = await SkinRig.pump(tester, store: store);
      await first.preview();
      first.record.leave();
      first.stop();
      final rig = await SkinRig.pump(tester, store: store);
      await tester.pump();
      await tester.pump();
      expect(rig.take, isNotNull);
      expect(rig.skin.drop, isNull);
      expect(strip, findsOneWidget);
      rig.stop();
    });

    testWidgets('without motion it is there at once', (tester) async {
      final rig = await SkinRig.pump(tester, speed: ChromeMotionSpeed.instant);
      await rig.preview(settles: false);
      expect(rig.skin.drop, isNull);
      expect(find.byType(ChatRecordRow), findsNothing);
      expect(strip, findsOneWidget);
    });
  });

  group('the line', () {
    testWidgets('a tap plays, another holds', (tester) async {
      final rig = await SkinRig.pump(tester);
      await rig.preview();
      expect(time('0:11'), findsOneWidget);
      final words = tester.getRect(time('0:11'));
      expect(words.center.dy, closeTo(rig.middle.dy, 0.5));
      expect(words.height, lessThan(20));
      await tester.tapAt(at(rig, 5.5));
      await tester.pump();
      expect(rig.playback!.isPlaying, isTrue);
      rig.session.listen(const Duration(seconds: 3));
      await rig.run(ms(300));
      expect(time('0:03'), findsOneWidget);
      await tester.tapAt(at(rig, 5.5));
      await tester.pump();
      expect(rig.playback!.isPlaying, isFalse);
    });

    testWidgets('a burst of taps ends as the last one says', (tester) async {
      final rig = await SkinRig.pump(tester);
      await rig.preview();
      for (var i = 0; i < 5; i++) {
        await tester.tapAt(at(rig, 5.5));
      }
      await tester.pump();
      expect(rig.playback!.isPlaying, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a slide along it seeks and plays on', (tester) async {
      final rig = await SkinRig.pump(tester);
      await rig.preview();
      rig.record.playPreview();
      await tester.pump();
      final finger = await tester.startGesture(at(rig, 5.5));
      await finger.moveTo(at(rig, 8));
      await tester.pump();
      expect(rig.playback!.isPlaying, isFalse);
      expect(rig.playback!.position.inMilliseconds, closeTo(8000, 30));
      await finger.up();
      await tester.pump();
      expect(rig.playback!.isPlaying, isTrue);
      expect(rig.take!.trim, isNull);
    });

    testWidgets('a handle cuts, and what plays goes on from there', (
      tester,
    ) async {
      final rig = await SkinRig.pump(tester);
      await rig.preview();
      rig.record.playPreview();
      await tester.pump();
      final finger = await tester.startGesture(at(rig, 0, beside: -9));
      await tester.pump();
      expect(rig.playback!.isPlaying, isFalse);
      await finger.moveTo(at(rig, 3, beside: -9));
      await rig.run(ms(400));
      expect(find.text('0:03 - 0:11'), findsOneWidget);
      expect(time('0:08'), findsOneWidget);
      expect(rig.take!.trim, isNull);
      expectChromeText(tester);
      await finger.up();
      await tester.pump();
      await tester.pump();
      expect(rig.take!.trim!.start.inMilliseconds, closeTo(3000, 30));
      expect(rig.playback!.isPlaying, isTrue);
      expect(
        rig.playback!.position.inMilliseconds,
        closeTo(rig.take!.trim!.start.inMilliseconds, 1),
      );
      await rig.run(ms(400));
      expect(find.text('0:03 - 0:11'), findsNothing);
    });

    testWidgets('standing still, a cut starts nothing', (tester) async {
      final rig = await SkinRig.pump(tester);
      await rig.preview();
      await tester.dragFrom(at(rig, 11, beside: 9), const Offset(-60, 0));
      await tester.pump();
      expect(rig.take!.trim, isNotNull);
      expect(rig.playback!.isPlaying, isFalse);
    });

    testWidgets('a preset plays the end that was cut', (tester) async {
      final rig = await SkinRig.pump(
        tester,
        style: ChatRecordStyle.android.copyWith(
          preview: RecordPreviewSpec.android.copyWith(
            replay: const Duration(seconds: 1),
          ),
        ),
      );
      await rig.preview();
      await tester.dragFrom(at(rig, 11, beside: 9), const Offset(-60, 0));
      await tester.pump();
      await tester.pump();
      expect(rig.playback!.isPlaying, isTrue);
      expect(
        rig.playback!.position,
        rig.take!.trim!.end - const Duration(seconds: 1),
      );
    });

    testWidgets('the handles keep a width between them', (tester) async {
      final rig = await SkinRig.pump(tester);
      await rig.preview();
      final width = tester.getSize(strip).width - 28;
      await tester.dragFrom(at(rig, 11, beside: 9), const Offset(-900, 0));
      await tester.pump();
      await tester.pump();
      expect(
        rig.take!.trim!.end.inMilliseconds,
        closeTo(11000 * 40 / width, 5),
      );
    });

    testWidgets('where nothing cuts and nothing plays it only shows', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rig = await SkinRig.pump(tester, trimRules: null, plays: false);
      await rig.preview();
      await tester.dragFrom(at(rig, 0, beside: -9), const Offset(80, 0));
      await tester.tapAt(at(rig, 5.5));
      await tester.pump();
      expect(rig.take!.trim, isNull);
      expect(rig.playback, isNull);
      expect(find.bySemanticsLabel(strings.trimStart), findsNothing);
      expect(find.bySemanticsLabel(strings.play), findsNothing);
      semantics.dispose();
    });

    testWidgets('a screen reader plays it and moves its handles', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rig = await SkinRig.pump(tester);
      await rig.preview();
      final play = tester.getSemantics(find.bySemanticsLabel(strings.play));
      play.owner!.performAction(play.id, SemanticsAction.tap);
      await tester.pump();
      expect(rig.playback!.isPlaying, isTrue);
      expect(find.bySemanticsLabel(strings.pause), findsOneWidget);
      final end = tester.getSemantics(find.bySemanticsLabel(strings.trimEnd));
      end.owner!.performAction(end.id, SemanticsAction.decrease);
      await tester.pump();
      await tester.pump();
      expect(rig.take!.trim!.end, const Duration(seconds: 10));
      semantics.dispose();
    });

    testWidgets('time runs from the left where the text runs from the right', (
      tester,
    ) async {
      final rig = await SkinRig.pump(tester, direction: TextDirection.rtl);
      await rig.preview();
      final row = tester.getRect(find.byType(ChatRecordPreview));
      expect(row.right - tester.getRect(strip).right, 45);
      final finger = await tester.startGesture(at(rig, 0, beside: -9));
      await finger.moveBy(at(rig, 2) - at(rig, 0));
      await tester.pump();
      expect(
        tester.widget<Text>(find.text('0:02 - 0:11')).textDirection,
        TextDirection.ltr,
      );
      await finger.up();
      await tester.pump();
      await tester.pump();
      expect(rig.take!.trim!.start.inMilliseconds, closeTo(2000, 30));
    });
  });

  group('the pill over the button', () {
    testWidgets('goes on with the recording', (tester) async {
      final semantics = tester.ensureSemantics();
      final rig = await SkinRig.pump(tester);
      await rig.preview();
      expect(find.bySemanticsLabel(strings.resume), findsOneWidget);
      await tester.tapAt(rig.middle + pause);
      await tester.pump();
      await tester.pump();
      expect(rig.record.value.phase, isA<RecordPhase$RecordingLocked>());
      expect(rig.skin.panel.value, ChatRecordPanel.recording);
      // The pill is where it was, not on its way up again.
      expect(rig.skin.lockMoment.isResumed, isTrue);
      rig.stop();
      semantics.dispose();
    });

    testWidgets('is not there when nothing can go on', (tester) async {
      final semantics = tester.ensureSemantics();
      final rig = await SkinRig.pump(tester, recordsOn: false);
      await rig.preview();
      expect(find.bySemanticsLabel(strings.resume), findsNothing);
      await tester.tapAt(rig.middle + pause);
      await tester.pump();
      expect(rig.record.value.phase, isA<RecordPhase$Preview>());
      semantics.dispose();
    });

    testWidgets('has a button in the row where a style has no pill', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rig = await SkinRig.pump(
        tester,
        style: ChatRecordStyle.web,
        policy: ChatRecordPolicy.web,
      );
      rig.record.activate();
      await tester.pump();
      rig.session.record(const Duration(seconds: 5), level: 0.4);
      rig.session.stopToPreview();
      await rig.run(ms(700));
      await tester.tap(find.bySemanticsLabel(strings.resume));
      await tester.pump();
      await tester.pump();
      expect(rig.record.value.phase, isA<RecordPhase$RecordingLocked>());
      rig.stop();
      semantics.dispose();
    });

    testWidgets('a cut take asks before, and a no keeps it', (tester) async {
      final asked = <ChatRecordQuestion>[];
      final rig = await SkinRig.pump(
        tester,
        hints: RecordSkinPolicies.android,
        confirm: (question) async {
          asked.add(question);
          return false;
        },
      );
      await rig.preview();
      await tester.dragFrom(at(rig, 0, beside: -9), const Offset(60, 0));
      await tester.pump();
      await tester.tapAt(rig.middle + pause);
      await tester.pump();
      await tester.pump();
      expect(asked, [ChatRecordQuestion.trim]);
      expect(rig.take!.trim, isNotNull);
    });
  });

  group('once', () {
    testWidgets('is offered only where the host lets it be', (tester) async {
      final semantics = tester.ensureSemantics();
      final rig = await SkinRig.pump(tester);
      await rig.preview();
      expect(find.bySemanticsLabel(strings.viewOnce), findsNothing);
      semantics.dispose();
    });

    testWidgets('is switched while it records and while it waits', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final rig = await SkinRig.pump(tester, offersViewOnce: true);
      await rig.lock();
      await tester.tapAt(rig.middle + once);
      await tester.pump();
      expect(rig.skin.isOnce, isTrue);
      await tester.tapAt(rig.middle + pause);
      await rig.run(ms(800));
      expect(rig.take!.viewOnce, isTrue);
      await tester.tapAt(rig.middle + once);
      await rig.run(ms(400));
      expect(rig.take!.viewOnce, isFalse);
      expect(
        tester.getSemantics(find.bySemanticsLabel(strings.viewOnce)),
        matchesSemantics(
          label: strings.viewOnce,
          isButton: true,
          hasToggledState: true,
          isToggled: false,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });
  });

  group('thrown away', () {
    testWidgets('a burst of taps on the bin does it once', (tester) async {
      var asked = 0;
      final rig = await SkinRig.pump(
        tester,
        confirm: (question) async {
          asked++;
          return true;
        },
      );
      await rig.preview();
      final row = tester.getRect(find.byType(ChatRecordPreview));
      for (var i = 0; i < 6; i++) {
        await tester.tapAt(row.centerLeft + const Offset(22, 0));
      }
      await tester.pump();
      await tester.pump();
      expect(asked, lessThanOrEqualTo(1));
      expect(rig.record.value.phase, isA<RecordPhase$Idle>());
      expect(rig.skin.preview.leaving, RecordLeaving.cancelled);
      expect(rig.skin.dust, isNotNull);
      // The line is still there to crumble.
      expect(strip, findsOneWidget);
      await rig.run(ms(380));
      expect(rig.skin.panel.value, ChatRecordPanel.none);
      expect(find.byKey(SkinRig.field), findsOneWidget);
      await rig.run(ms(1400));
      expect(rig.skin.preview.isShown, isFalse);
      expect(rig.skin.dust, isNull);
      expect(tester.takeException(), isNull);
    });
  });

  group('sent', () {
    testWidgets('a burst of taps sends one, and the row fades', (tester) async {
      final rig = await SkinRig.pump(tester);
      await rig.preview();
      for (var i = 0; i < 6; i++) {
        await tester.tapAt(rig.middle);
      }
      await tester.pump();
      await tester.pump();
      expect(rig.sent, ['chat']);
      expect(rig.skin.preview.leaving, RecordLeaving.sent);
      expect(rig.skin.dust, isNull);
      await rig.run(ms(700));
      expect(rig.sent, ['chat']);
      expect(rig.skin.panel.value, ChatRecordPanel.none);
      expect(rig.skin.preview.isShown, isFalse);
    });
  });

  group('a host', () {
    testWidgets('puts its own parts in every place', (tester) async {
      Widget part(String name) => Text(name);
      final rig = await SkinRig.pump(
        tester,
        offersViewOnce: true,
        dropBuilder: (context, skin) => part('drop'),
        onceBuilder: (context, skin) => part('once'),
        deleteBuilder: (context, skin) => part('delete'),
        stripBuilder: (context, skin) => part('strip'),
      );
      await rig.preview(settles: false);
      for (final name in ['drop', 'once', 'delete', 'strip']) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      expect(strip, findsNothing);
      rig.stop();
    });

    testWidgets('without the drop the line fades in', (tester) async {
      final rig = await SkinRig.pump(
        tester,
        style: ChatRecordStyle.android.copyWith(
          preview: RecordPreviewSpec.android.copyWith(withoutDrop: true),
        ),
      );
      await rig.preview(settles: false);
      expect(rig.skin.drop, isNull);
      expect(strip, findsOneWidget);
      rig.stop();
    });

    testWidgets('every preset draws from the pause to the end', (tester) async {
      for (final (style, policy) in [
        (ChatRecordStyle.android, ChatRecordPolicy.android),
        (ChatRecordStyle.ios, ChatRecordPolicy.ios),
        (ChatRecordStyle.desktop, ChatRecordPolicy.desktop),
        (ChatRecordStyle.web, ChatRecordPolicy.web),
      ]) {
        final rig = await SkinRig.pump(tester, style: style, policy: policy);
        rig.record.activate();
        await tester.pump();
        rig.session.record(const Duration(seconds: 5), level: 0.4);
        rig.session.stopToPreview();
        await rig.run(ms(700));
        expect(strip, findsOneWidget);
        rig.skin.cancel();
        await rig.run(ms(1800));
        expect(rig.skin.preview.isShown, isFalse);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
