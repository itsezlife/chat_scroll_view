/// The row of an item seen once while the item is away: the rest of its bubble
/// goes along with it and fades.
///
/// **Seam:** `ViewOnceRow` over a `ViewOnceController`, its pixels.
library;

import 'dart:ui' as ui;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../view_once_rig.dart';

void main() {
  const fill = Color(0xFFFF0000);
  // The lower half of a bubble of 100 x 100, which stands 50 down in the box.
  final part = RRect.fromLTRBR(0, 50, 100, 100, Radius.zero);

  Future<ViewOnceRig> pump(
    WidgetTester tester, {
    ValueGetter<RRect?>? part,
    VoidCallback? onTap,
  }) async {
    final rig = ViewOnceRig();
    addTearDown(rig.once.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            child: SizedBox(
              width: 100,
              height: 200,
              child: Align(
                child: ViewOnceRow(
                  once: rig.once,
                  itemId: ViewOnceRig.request().entry.item.id,
                  part: part,
                  child: GestureDetector(
                    onTap: onTap,
                    child: const SizedBox.square(
                      dimension: 100,
                      child: ColoredBox(color: fill),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return rig;
  }

  /// How opaque the middle of the box is at each of [heights].
  Future<List<int>> alphas(WidgetTester tester, List<int> heights) async {
    final box = tester.renderObject<RenderRepaintBoundary>(
      find
          .ancestor(
            of: find.byType(ViewOnceRow),
            matching: find.byType(RepaintBoundary),
          )
          .first,
    );
    final bytes = await tester.runAsync(() async {
      final image = await box.toImage();
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      image.dispose();
      return data!;
    });
    return [for (final y in heights) bytes!.getUint8((y * 100 + 50) * 4 + 3)];
  }

  testWidgets('home, all of the bubble but its part shows, and on the way it '
      'goes along and fades', (tester) async {
    final rig = await pump(tester, part: () => part);
    expect(await alphas(tester, [40, 75, 125, 160]), [0, 255, 255, 0]);

    await rig.once.open(ViewOnceRig.request());
    await tester.pump();
    expect(await alphas(tester, [40, 75, 125, 160]), [0, 255, 0, 0]);

    rig.once.moved(const ViewOnceAway(0.5, Offset(0, -30)));
    await tester.pump();
    final [above, name, below] = await alphas(tester, [10, 40, 90]);
    expect([above, below], [0, 0]);
    expect(name, closeTo(128, 1));

    rig.once.moved(ViewOnceAway.gone);
    await tester.pump();
    expect(await alphas(tester, [40, 75, 125, 160]), [0, 0, 0, 0]);

    rig.once
      ..close()
      ..left();
    await tester.pump();
    expect(await alphas(tester, [40, 75, 125, 160]), [0, 255, 255, 0]);
  });

  testWidgets('without a part nothing of it shows, and it takes no press', (
    tester,
  ) async {
    var taps = 0;
    final rig = await pump(tester, onTap: () => taps++);
    await tester.tap(find.byType(ViewOnceRow));
    expect(taps, 1);
    await rig.once.open(ViewOnceRig.request());
    await tester.pump();
    expect(await alphas(tester, [75, 125]), [0, 0]);
    await tester.tap(find.byType(ViewOnceRow), warnIfMissed: false);
    expect(taps, 1);
    rig.once
      ..close()
      ..left();
  });
}
