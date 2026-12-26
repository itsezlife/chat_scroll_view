/// The composer's row while a recorded round video waits to be sent.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import 'chat_record_round_rig.dart';

void main() {
  final strip = find.byType(ChatRecordTrimStrip);

  RecordTrim? trimOf(RoundRig rig) => rig.round.take?.trim;

  // Where a time of a four second take is on the screen.
  double at(WidgetTester tester, double seconds) {
    final rect = tester.getRect(strip);
    return rect.left + 12 + (rect.width - 24) * seconds / 4;
  }

  testWidgets('it stands beside the send button, and comes in after the '
      'picture has settled', (tester) async {
    final rig = await RoundRig.pump(tester);
    await rig.lock(milliseconds: 4000);
    rig.session.stopToPreview();
    await tester.pump();
    double shown() => tester
        .widget<FadeTransition>(
          find.ancestor(of: strip, matching: find.byType(FadeTransition)).first,
        )
        .opacity
        .value;
    await rig.run(420);
    expect(shown(), 0);
    await rig.run(170);
    expect(shown(), 1);
    final line = tester.getRect(strip);
    expect(line.left, 7 + 56);
    expect(line.height, 32);
    expect(line.center.dy, closeTo(rig.middle.dy, 0.01));
    expectChromeText(tester);
  });

  testWidgets('a handle cuts once it is let go', (tester) async {
    final rig = await RoundRig.pump(tester);
    await rig.preview();
    final finger = await tester.startGesture(
      Offset(at(tester, 0), rig.middle.dy),
    );
    await tester.pump();
    await finger.moveTo(Offset(at(tester, 1.5), rig.middle.dy));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('0:01'), findsOneWidget);
    expectChromeText(tester);
    expect(trimOf(rig), isNull);
    await finger.up();
    await tester.pump();
    await tester.pump();
    expect(find.text('0:01'), findsNothing);
    expect(trimOf(rig)?.start.inMilliseconds, closeTo(1500, 20));
    expect(trimOf(rig)?.end, const Duration(seconds: 4));
  });

  testWidgets('no less than a second is kept', (tester) async {
    final rig = await RoundRig.pump(tester);
    await rig.preview();
    await tester.dragFrom(
      Offset(at(tester, 4), rig.middle.dy),
      const Offset(-600, 0),
    );
    await tester.pump();
    await tester.pump();
    expect(trimOf(rig)?.end, const Duration(seconds: 1));
  });

  testWidgets('a second finger moves nothing, a taken one cuts nothing', (
    tester,
  ) async {
    final rig = await RoundRig.pump(tester);
    await rig.preview();
    final first = await tester.startGesture(
      Offset(at(tester, 0), rig.middle.dy),
    );
    final second = await tester.startGesture(
      Offset(at(tester, 4), rig.middle.dy),
    );
    await second.moveBy(const Offset(-80, 0));
    await second.up();
    await tester.pump();
    expect(trimOf(rig), isNull);
    await first.moveBy(const Offset(60, 0));
    await first.cancel();
    await tester.pump();
    expect(trimOf(rig), isNull);
  });

  testWidgets('where nothing can be cut there are no handles', (tester) async {
    final semantics = tester.ensureSemantics();
    final rig = await RoundRig.pump(tester, canTrim: false);
    await rig.preview();
    expect(find.bySemanticsLabel('Start of the video'), findsNothing);
    await tester.dragFrom(
      Offset(at(tester, 0), rig.middle.dy),
      const Offset(60, 0),
    );
    await tester.pump();
    expect(trimOf(rig), isNull);
    semantics.dispose();
  });

  testWidgets('a screen reader moves the handles', (tester) async {
    final semantics = tester.ensureSemantics();
    final rig = await RoundRig.pump(tester);
    await rig.preview();
    final strings = ChromeStringsPresets.english.record!;
    final node = tester.getSemantics(find.bySemanticsLabel(strings.trimStart));
    expect(node.value, '0:00');
    expect(node.increasedValue, '0:01');
    node.owner!.performAction(node.id, SemanticsAction.increase);
    await tester.pump();
    await tester.pump();
    expect(trimOf(rig)?.start, const Duration(seconds: 1));
    semantics.dispose();
  });

  testWidgets('a burst of taps on the bin throws it away once', (tester) async {
    final semantics = tester.ensureSemantics();
    final rig = await RoundRig.pump(tester);
    await rig.preview();
    final bin = tester.getCenter(
      find.bySemanticsLabel(ChromeStringsPresets.english.record!.delete),
    );
    for (var i = 0; i < 5; i++) {
      await tester.tapAt(bin);
    }
    await tester.pump();
    await tester.pump();
    expect(rig.record.value.panel, isNot(ChatRecordPanel.preview));
    expect(rig.round.moment.leaving, RecordLeaving.cancelled);
    await rig.run(700);
    expect(rig.round.moment.isShown, isFalse);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('time runs from the left where the text runs from the right', (
    tester,
  ) async {
    final rig = await RoundRig.pump(tester, direction: TextDirection.rtl);
    await rig.preview();
    await tester.dragFrom(
      Offset(at(tester, 0), rig.middle.dy),
      Offset(at(tester, 1) - at(tester, 0), 0),
    );
    await tester.pump();
    await tester.pump();
    expect(trimOf(rig)?.start.inMilliseconds, closeTo(1000, 20));
  });

  testWidgets('a host gives the pictures and the bin', (tester) async {
    final times = <int, Duration>{};
    final rig = await RoundRig.pump(
      tester,
      frameBuilder: (context, time, index) {
        times[index] = time;
        return const SizedBox.expand();
      },
      deleteBuilder: (context) => const Text('bin'),
    );
    await rig.preview();
    expect(find.text('bin'), findsOneWidget);
    final cells = (tester.getSize(strip).width / 28).ceil();
    expect(times.length, cells);
    expect(times[0], Duration.zero);
    expect(times[cells - 1]!, lessThan(const Duration(seconds: 4)));
  });

  testWidgets('it is there at once without motion', (tester) async {
    final rig = await RoundRig.pump(tester, speed: ChromeMotionSpeed.instant);
    await rig.lock(milliseconds: 3000);
    rig.session.stopToPreview();
    await tester.pump();
    await tester.pump();
    expect(
      tester
          .widget<FadeTransition>(
            find
                .ancestor(of: strip, matching: find.byType(FadeTransition))
                .first,
          )
          .opacity
          .value,
      1,
    );
  });
}
