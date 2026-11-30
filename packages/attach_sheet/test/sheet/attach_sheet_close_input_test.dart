import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sheet_rig.dart';

/// The screen under the sheet takes a tap on the first frame after the
/// sheet's close has settled on the screen: nothing of the sheet (its
/// route, its barrier) outlives what the user sees.
void main() {
  const size = Size(400, 800);
  const ratio = 3.0;
  // One physical pixel.
  const pixel = 1 / ratio;
  const frame = Duration(microseconds: 16667);
  const anchor = Rect.fromLTWH(8, 750, 44, 44);
  final sheet = find.byKey(const ValueKey('attach-sheet'));

  /// Pumps frames until the close has settled on the screen: the sheet is
  /// gone, below the bottom edge, or on the attach button, and moved less
  /// than a physical pixel since the frame before. Returns the frames it
  /// took.
  Future<int> settleOnScreen(WidgetTester tester, {Rect? into}) async {
    Rect? last;
    for (var frames = 1; frames <= 600; frames++) {
      await tester.pump(frame);
      if (sheet.evaluate().isEmpty) return frames;
      final rect = tester.getRect(sheet);
      final placed = switch (into) {
        null => rect.top >= size.height,
        final anchor =>
          (rect.left - anchor.left).abs() < pixel &&
              (rect.top - anchor.top).abs() < pixel &&
              (rect.right - anchor.right).abs() < pixel &&
              (rect.bottom - anchor.bottom).abs() < pixel,
      };
      final still = switch (last) {
        null => false,
        final last =>
          (rect.top - last.top).abs() < pixel &&
              (rect.left - last.left).abs() < pixel &&
              (rect.width - last.width).abs() < pixel &&
              (rect.height - last.height).abs() < pixel,
      };
      last = rect;
      if (placed && still) return frames;
    }
    fail('the close never settled on the screen');
  }

  Future<void> expectTapReachesScreen(WidgetTester tester, SheetRig rig) async {
    await tester.pump(frame);
    await tester.tapAt(const Offset(200, 100));
    expect(rig.screenTaps, 1, reason: 'the tap reached the screen');
    expect(rig.closed, isTrue);
  }

  for (final (name, policy) in [
    ('iOS', const AttachSheetPolicy.ios()),
    ('Android', const AttachSheetPolicy.android()),
  ]) {
    group(name, () {
      testWidgets('a pull past the dismiss distance', (tester) async {
        final rig = await SheetRig.open(tester, policy: policy, size: size);
        await rig.drag(200);
        await settleOnScreen(tester);
        await expectTapReachesScreen(tester, rig);
      });

      testWidgets('a flick down', (tester) async {
        final rig = await SheetRig.open(tester, policy: policy, size: size);
        await rig.fling(200, 800);
        await settleOnScreen(tester);
        await expectTapReachesScreen(tester, rig);
      });

      testWidgets('a close the content asks for', (tester) async {
        final rig = await SheetRig.open(tester, policy: policy, size: size);
        rig.controller.close(const AttachOutcome.cancelled()).ignore();
        await settleOnScreen(tester);
        await expectTapReachesScreen(tester, rig);
      });
    });
  }

  testWidgets('iOS: a close back into the attach button', (tester) async {
    final rig = await SheetRig.open(
      tester,
      policy: const AttachSheetPolicy.ios(),
      size: size,
      opening: const AttachSheetOpening(anchor: anchor),
    );
    // Not awaited: it completes as the close ends.
    rig.controller.close(const AttachOutcome.cancelled()).ignore();
    await settleOnScreen(tester, into: anchor);
    await expectTapReachesScreen(tester, rig);
  });
}
