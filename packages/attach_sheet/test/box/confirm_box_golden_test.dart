import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_baseline/golden_baseline.dart';

import 'confirm_box_rows_rig.dart';

// Regenerate with `scripts/goldens --update` (baselines are the CI runner's).
// The box's file rows per platform family: a badge of every colour, a name
// cut in the middle, the size and the remove control.
void main() {
  useGoldenBaselines('test/box/confirm_box_golden_test.dart');

  for (final (name, policy) in [
    ('desktop', ConfirmBoxRowsRig.desktop),
    ('web', ConfirmBoxRowsRig.web),
  ]) {
    testWidgets('file rows $name', (tester) async {
      await ConfirmBoxRowsRig.pump(
        tester,
        policy: policy,
        files: [
          ConfirmBoxRowsRig.file('letter.docx', size: 900),
          ConfirmBoxRowsRig.file('table.xls', size: 4 << 20),
          ConfirmBoxRowsRig.file(
            'quarterly-report-of-the-whole-company-with-notes-final.pdf',
          ),
          ConfirmBoxRowsRig.file('photos.zip', size: 3 << 30),
        ],
      );
      await expectLater(
        find.byType(ConfirmBoxView),
        matchesGoldenFile('goldens/confirm_box_rows_$name.png'),
      );
    });
  }
}
