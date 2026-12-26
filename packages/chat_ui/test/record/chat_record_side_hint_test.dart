/// The hints beside the lock, the pause and the button for once.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import 'chat_record_skin_rig.dart';

void main() {
  final strings = ChromeStringsPresets.english.record!;
  Duration ms(int value) => Duration(milliseconds: value);
  const once = Offset(0, -126);

  Future<SkinRig> pump(
    WidgetTester tester, {
    Map<RecordHint, int?> hints = const {
      RecordHint.lock: 3,
      RecordHint.pause: 3,
      RecordHint.viewOnce: 3,
    },
    TextDirection direction = TextDirection.ltr,
    ChatRecordPartBuilder? builder,
  }) => SkinRig.pump(
    tester,
    offersViewOnce: true,
    direction: direction,
    sideHintBuilder: builder,
    hints: RecordSkinPolicy(hints: hints),
  );

  testWidgets('held, it tells of the lock until the finger is on its way', (
    tester,
  ) async {
    final rig = await pump(tester);
    final press = await tester.startGesture(rig.middle);
    await tester.pump(ms(200));
    await rig.run(ms(100));
    expect(rig.skin.sideHint.value, isNull);
    await rig.run(ms(500));
    expect(find.text(strings.slideToLock), findsOneWidget);
    expectChromeText(tester);
    // Beside the pill, and pointing at it.
    final box = tester.getRect(
      find.ancestor(
        of: find.text(strings.slideToLock),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is RecordSideHintPainter,
        ),
      ),
    );
    expect(box.right, closeTo(rig.middle.dx - 18 - 4, 0.5));
    expect(box.left, greaterThanOrEqualTo(8));
    await rig.slide(press, const Offset(0, -30));
    await rig.run(ms(400));
    expect(find.text(strings.slideToLock), findsNothing);
    await press.up();
    await rig.run(ms(1500));
  });

  testWidgets('locked, it tells of the pause, and a touch takes it away', (
    tester,
  ) async {
    final rig = await pump(tester, hints: const {RecordHint.pause: 3});
    await rig.lock();
    expect(find.text(strings.pauseHint), findsOneWidget);
    await tester.tapAt(const Offset(100, 100));
    await rig.run(ms(400));
    expect(find.text(strings.pauseHint), findsNothing);
    rig.stop();
  });

  testWidgets('it goes by itself', (tester) async {
    final rig = await pump(tester, hints: const {RecordHint.pause: 3});
    await rig.lock();
    await rig.run(ms(3200));
    await rig.run(ms(400));
    expect(find.text(strings.pauseHint), findsNothing);
    rig.stop();
  });

  testWidgets('one that is not due stays away', (tester) async {
    final rig = await pump(tester, hints: const {});
    await rig.lock();
    expect(rig.skin.sideHint.value, isNull);
    rig.stop();
  });

  testWidgets('waiting, it tells of the button for once, and what it did', (
    tester,
  ) async {
    final rig = await pump(tester, hints: const {RecordHint.viewOnce: 3});
    await rig.preview();
    await rig.run(ms(300));
    expect(find.text(strings.viewOnceHint), findsOneWidget);
    await tester.tapAt(rig.middle + once);
    await rig.run(ms(700));
    expect(find.text(strings.viewOnceVoiceOn), findsOneWidget);
    expect(find.text(strings.viewOnceHint), findsNothing);
    await tester.tapAt(rig.middle + once);
    await rig.run(ms(500));
    expect(rig.skin.sideHint.value, isNull);
    expect(find.text(strings.viewOnceVoiceOn), findsNothing);
  });

  testWidgets('it is on the other side where the text runs from the right', (
    tester,
  ) async {
    final rig = await pump(
      tester,
      hints: const {RecordHint.pause: 3},
      direction: TextDirection.rtl,
    );
    await rig.lock();
    expect(
      tester.getRect(find.text(strings.pauseHint)).left,
      greaterThan(rig.middle.dx + 18),
    );
    rig.stop();
  });

  testWidgets('a host puts its own box there', (tester) async {
    final rig = await pump(
      tester,
      hints: const {RecordHint.pause: 3},
      builder: (context, skin) => Text('own ${skin.sideHint.value?.name}'),
    );
    await rig.lock();
    expect(find.text('own pause'), findsOneWidget);
    expect(find.text(strings.pauseHint), findsNothing);
    rig.stop();
  });
}
