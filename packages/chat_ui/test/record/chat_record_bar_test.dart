/// The control as a bar: click to record, the bars of the voice, a bin and a
/// pause.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/src/record/skin/record_painters.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import 'chat_record_skin_rig.dart';

void main() {
  final strings = ChromeStringsPresets.english.record!;
  const second = Duration(seconds: 1);

  Future<SkinRig> pump(
    WidgetTester tester, {
    ChatRecordForms forms = ChatRecordForms.web,
    ChromeInputClass input = ChromeInputClass.mouse,
    Size size = const Size(384, 500),
    TextDirection direction = TextDirection.ltr,
    ChromeThemeData? theme,
    bool recordsOn = true,
    Duration minimum = Duration.zero,
    ChatRecordPartBuilder? dotBuilder,
    ChatRecordPartBuilder? timeBuilder,
    ChatRecordPartBuilder? waveBuilder,
    ChatRecordPartBuilder? cancelBuilder,
    ChatRecordPartBuilder? pauseBuilder,
  }) => SkinRig.pump(
    tester,
    forms: forms,
    policy: ChatRecordPolicy.web,
    hints: RecordSkinPolicies.web,
    input: input,
    size: size,
    direction: direction,
    theme: theme,
    recordsOn: recordsOn,
    minimum: minimum,
    trimRules: null,
    dotBuilder: dotBuilder,
    timeBuilder: timeBuilder,
    waveBuilder: waveBuilder,
    rowCancelBuilder: cancelBuilder,
    pauseBuilder: pauseBuilder,
  );

  Finder button(String label) => find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.label == label,
  );
  final bin = button(strings.cancel);
  final pause = button(strings.pause);
  final wave = find.byWidgetPredicate(
    (widget) =>
        widget is CustomPaint && widget.painter is RecordLiveWavePainter,
  );

  group('the look of a window', () {
    // Two looks that can be told apart.
    final narrow = ChatRecordStyle.web.copyWith(
      row: ChatRecordStyle.web.row.copyWith(height: 50),
    );
    final touch = ChatRecordStyle.web.copyWith(
      row: ChatRecordStyle.web.row.copyWith(height: 60),
    );
    final forms = ChatRecordForms(
      touch: touch,
      mouse: ChatRecordStyle.web,
      narrowMouse: narrow,
    );

    testWidgets('V-08: is picked before anything is recorded, and again as '
        'the window grows', (tester) async {
      final rig = await pump(tester, forms: forms);
      expect(rig.skin.width, RecordWidthClass.narrow);
      expect(rig.record.layout.width, RecordWidthClass.narrow);
      expect(rig.skin.style, narrow);
      await rig.click();
      await rig.run(second ~/ 4);
      expect(tester.getSize(find.byType(ChatRecordRow)).height, 50);
      tester.view.physicalSize = const Size(900, 500);
      await tester.pump();
      await tester.pump();
      expect(rig.skin.style, ChatRecordStyle.web);
      expect(rig.record.layout.width, RecordWidthClass.wide);
      expect(tester.getSize(find.byType(ChatRecordRow)).height, 44);
      expect(rig.record.value.isRecording, isTrue);
      rig.stop();
    });

    testWidgets('V-08: is picked by what points last', (tester) async {
      final rig = await pump(tester, forms: forms);
      expect(rig.skin.style, narrow);
      await tester.tapAt(const Offset(100, 100));
      await tester.pump();
      expect(rig.skin.style, touch);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(10, 10));
      await mouse.moveTo(const Offset(20, 20));
      await tester.pump();
      expect(rig.skin.style, narrow);
      await mouse.removePointer();
    });

    testWidgets('a style that is set is the one of every window', (
      tester,
    ) async {
      final rig = await pump(tester, forms: forms);
      rig.skin.style = ChatRecordStyle.ios;
      expect(rig.skin.forms, const ChatRecordForms.all(ChatRecordStyle.ios));
      tester.view.physicalSize = const Size(900, 500);
      await tester.pump();
      expect(rig.skin.style, ChatRecordStyle.ios);
    });
  });

  testWidgets('R-29, R-34: a click records without a hold, another sends', (
    tester,
  ) async {
    final rig = await pump(tester);
    await rig.click();
    expect(rig.record.value.phase, isA<RecordPhase$RecordingLocked>());
    await rig.run(second);
    expect(find.byType(ChatRecordRow), findsOneWidget);
    await rig.click();
    expect(rig.sent, ['chat']);
    await rig.run(second);
    expect(find.byKey(SkinRig.field), findsOneWidget);
  });

  testWidgets('R-29: a burst of clicks sends once and records nothing new', (
    tester,
  ) async {
    final rig = await pump(tester);
    await rig.click();
    await rig.run(second);
    for (var i = 0; i < 6; i++) {
      await rig.click();
    }
    expect(rig.sent, ['chat']);
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    await rig.run(second);
  });

  testWidgets('R-34: what is sent too soon is thrown away', (tester) async {
    final rig = await pump(tester, minimum: second ~/ 2);
    await rig.click();
    await rig.run(second ~/ 5);
    await rig.click();
    await rig.run(second);
    expect(rig.sent, isEmpty);
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
  });

  testWidgets('R-35: the bin throws it away, once', (tester) async {
    final rig = await pump(tester);
    await rig.click();
    await rig.run(second);
    await tester.tap(bin);
    await tester.tap(bin, warnIfMissed: false);
    await tester.pump();
    expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    await rig.run(second);
    expect(rig.sent, isEmpty);
    expect(find.byKey(SkinRig.field), findsOneWidget);
  });

  testWidgets('R-36: the pause gives the take, and the bars go on from where '
      'they were', (tester) async {
    final rig = await pump(tester);
    await rig.click();
    await rig.run(second, level: 0.5);
    final before = rig.skin.bars.length;
    expect(before, inInclusiveRange(20, 24));
    await tester.tap(pause);
    await tester.pump();
    await rig.run(second ~/ 2);
    expect(find.byType(ChatRecordPreview), findsOneWidget);
    expect(rig.record.value.phase, isA<RecordPhase$Preview>());
    await tester.tap(button(strings.resume));
    await tester.pump();
    await rig.run(second ~/ 2, level: 0.5);
    expect(rig.record.value.isRecording, isTrue);
    expect(rig.skin.bars.length, inInclusiveRange(before + 9, before + 13));
    await tester.tap(bin);
    await rig.run(second);
    await rig.click();
    await rig.run(second ~/ 10);
    expect(rig.skin.bars.length, lessThan(4), reason: 'another recording');
    rig.stop();
  });

  testWidgets('R-36: at its longest it waits in the preview: it cannot go on, '
      'and a click sends it', (tester) async {
    final rig = await pump(tester, recordsOn: false);
    await rig.click();
    await rig.run(second);
    rig.session.stopToPreview();
    await tester.pump();
    await rig.run(second ~/ 2);
    expect(find.byType(ChatRecordPreview), findsOneWidget);
    expect(button(strings.resume), findsNothing);
    expect(button(strings.delete), findsOneWidget);
    await rig.click();
    expect(rig.sent, ['chat']);
    await rig.run(second);
  });

  group('the bar', () {
    testWidgets('every part is where the style puts it', (tester) async {
      final rig = await pump(tester);
      await rig.click();
      await rig.run(second, level: 0.5);
      final row = tester.getRect(find.byType(ChatRecordRow));
      Rect at(Finder finder) => tester.getRect(finder).shift(-row.topLeft);
      expect(at(bin), const Rect.fromLTWH(0, 2, 40, 40));
      expect(at(pause), Rect.fromLTWH(row.width - 40, 2, 40, 40));
      final tint = at(find.byKey(const ValueKey('record-pill')));
      expect(tint, Rect.fromLTRB(44, 2, row.width - 44, 42));
      final bars = at(wave);
      expect(bars.left, tint.left + 8 + 24 + 10);
      expect(bars.height, 28);
      expect(bars.center.dy, 22);
      final time = at(find.byType(RecordRollText));
      expect(time.right, closeTo(tint.right - 12, 0.5));
      expect(time.left - bars.right, greaterThanOrEqualTo(10));
      expect(rig.skin.time, matches(r'^0:0\d,\d\d$'));
      expect(
        tester.widget<RecordRollText>(find.byType(RecordRollText)).text,
        rig.skin.time,
      );
      // What is left of the dot as it goes is over the dot.
      expect(rig.skin.dotPlace!.dx + row.width + 22, closeTo(64, 0.01));
      expectChromeText(tester);
      rig.stop();
    });

    testWidgets('from right to left the buttons change sides and the time '
        'still runs to the right', (tester) async {
      final rig = await pump(tester, direction: TextDirection.rtl);
      await rig.click();
      await rig.run(second, level: 0.5);
      final row = tester.getRect(find.byType(ChatRecordRow));
      expect(tester.getRect(bin).right, row.right);
      expect(tester.getRect(pause).left, row.left);
      expect(
        tester.getRect(find.byType(RecordRollText)).left,
        greaterThan(tester.getRect(wave).right),
      );
      final dot = find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is RecordDotPainter,
      );
      expect(
        tester.getCenter(dot).dx,
        closeTo(rig.middle.dx - rig.skin.dotPlace!.dx, 0.01),
      );
      rig.stop();
    });

    testWidgets('a host changes its sizes and its colours', (tester) async {
      final own = ChatRecordStyle.web.copyWith(
        row: ChatRecordStyle.web.row.copyWith(
          bar: const RecordBarSpec(
            buttonSize: 36,
            iconSize: 18,
            binIcon: ChromeIconId.close,
            pillHeight: 30,
            pillStart: 4,
            wave: RecordLiveWaveSpec(height: 12, barWidth: 2),
          ),
        ),
      );
      final light = ChromeThemeData.fromPalette(const ChromePalette.light());
      const tint = Color(0xFF123456);
      final rig = await pump(
        tester,
        forms: ChatRecordForms.all(own),
        theme: light.copyWith(record: light.record.copyWith(pill: tint)),
      );
      await rig.click();
      await rig.run(second);
      expect(tester.getSize(bin), const Size.square(36));
      expect(
        find.descendant(
          of: bin,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is ChromeIcon &&
                widget.id == ChromeIconId.close &&
                widget.size == 18,
          ),
        ),
        findsOneWidget,
      );
      final pill = find.byKey(const ValueKey('record-pill'));
      expect(tester.getSize(pill).height, 30);
      expect(
        tester.widget<DecoratedBox>(pill).decoration,
        isA<BoxDecoration>().having((it) => it.color, 'colour', tint),
      );
      expect(tester.getSize(wave).height, 12);
      rig.stop();
    });

    testWidgets('a host draws each part itself, or leaves the bars out', (
      tester,
    ) async {
      final rig = await pump(
        tester,
        dotBuilder: (_, _) => const Text('dot'),
        timeBuilder: (_, skin) => const Text('time'),
        waveBuilder: (_, skin) => const Text('wave'),
        cancelBuilder: (_, skin) =>
            GestureDetector(onTap: skin.cancel, child: const Text('bin')),
        pauseBuilder: (_, skin) =>
            GestureDetector(onTap: skin.pause, child: const Text('pause')),
      );
      await rig.click();
      await rig.run(second);
      for (final part in ['dot', 'time', 'wave', 'bin', 'pause']) {
        expect(find.text(part), findsOneWidget);
      }
      rig.skin.style = ChatRecordStyle.web.copyWith(
        row: ChatRecordStyle.web.row.copyWith(
          bar: ChatRecordStyle.web.row.bar.copyWith(withoutWave: true),
        ),
      );
      await tester.pump();
      expect(find.text('wave'), findsNothing);
      expect(find.text('time'), findsOneWidget);
      await tester.tap(find.text('bin'));
      await rig.run(second);
      expect(rig.record.value.phase, isA<RecordPhase$Idle>());
    });
  });
}
