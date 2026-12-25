import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

/// A box of picked files laid open in a bare page, per platform family.
abstract final class ConfirmBoxRowsRig {
  static const AttachSheetPolicy desktop = AttachSheetPolicy.desktop();
  static const AttachSheetPolicy web = AttachSheetPolicy.web();

  static IntakeFile file(String name, {int size = 1536, String? mimeType}) =>
      IntakeFile(
        source: IntakeSource.path('/d/$name'),
        name: name,
        size: size,
        mimeType: mimeType,
      );

  static Finder row(String name) =>
      find.byKey(ValueKey('confirm-box-row-file:/d/$name'));

  static Finder delete(String name) =>
      find.byKey(ValueKey('confirm-box-delete-file:/d/$name'));

  static Future<ConfirmBoxController> pump(
    WidgetTester tester, {
    required AttachSheetPolicy policy,
    required List<IntakeFile> files,
    bool asFiles = false,
    ItemThumbnailBuilder? thumbnail,
    ChromePalette palette = const ChromePalette.light(),
    AttachTokens? attach,
    TextDirection direction = TextDirection.ltr,
    TextScaler textScaler = TextScaler.noScaling,
  }) async {
    tester.view
      ..physicalSize = const Size(600, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final box = ConfirmBoxController(
      policy: policy,
      selection: AttachSelection(
        policy: identical(policy, web)
            ? const AttachPolicy.web()
            : const AttachPolicy.desktop(),
        limits: const AttachLimits(),
      ),
      intake: FakeFileIntake(),
      asFiles: asFiles,
    )..addFiles(files);
    addTearDown(box.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: Directionality(
            textDirection: direction,
            child: ChromeThemeScope(
              palette: palette,
              attach: attach,
              child: ChromeStringsScope(
                strings: ChromeStringsPresets.english,
                child: child!,
              ),
            ),
          ),
        ),
        home: ChromeTextRoot(
          child: ConfirmBoxView(
            controller: box,
            slots: ConfirmBoxSlots(thumbnail: thumbnail),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return box;
  }
}
