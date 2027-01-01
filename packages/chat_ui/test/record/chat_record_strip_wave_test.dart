/// The trim line of a voice while its place still moves.
///
/// **Seam:** `ChatRecordStripWave`, pumped with a place of the test's own.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/src/record/skin/chat_record_strip_wave.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

void main() {
  testWidgets('a place that grows between two builds has its bars', (
    tester,
  ) async {
    const spec = RecordPreviewSpec.android;
    final width = ValueNotifier<double>(248);
    addTearDown(width.dispose);
    const take = RecordedTake(
      path: 'take.ogg',
      kind: RecordKind.voice,
      duration: Duration(seconds: 11),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ChromeThemeScope.data(
          data: ChromeThemeData.fromPalette(const ChromePalette.light()),
          child: ChatRecordStripWave(
            take: take,
            line: RecordTrimLine(
              width: 248,
              duration: take.duration,
              spec: spec.trim,
            ),
            wave: spec.wave,
            repaint: width,
            entryOf: () =>
                (track: Rect.fromLTWH(0, 0, width.value, 32), entry: 1),
          ),
        ),
      ),
    );
    for (final next in [256.0, 320.0, 200.0, 248.0]) {
      width.value = next;
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '$next wide');
    }
  });
}
