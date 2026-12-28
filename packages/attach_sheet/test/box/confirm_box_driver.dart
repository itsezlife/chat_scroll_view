import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' as content;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

/// A confirm box open over an empty page.
final class ConfirmBoxRig {
  ConfirmBoxRig._(this.tester, this.box);

  static IntakeFile photo(String name) => _file('/p/$name', 'image/jpeg');
  static IntakeFile video(String name) => _file('/v/$name', 'video/mp4');
  static IntakeFile doc(String name) => _file('/d/$name', 'application/pdf');
  static IntakeFile _file(String path, String type) => IntakeFile(
    source: IntakeSource.path(path),
    name: path.split('/').last,
    size: 900,
    mimeType: type,
  );

  final WidgetTester tester;
  final ConfirmBoxController box;
  AttachOutcome? outcome;

  String get title => tester
      .widget<Text>(find.byKey(const ValueKey('confirm-box-title')))
      .data!;

  static Future<ConfirmBoxRig> open(
    WidgetTester tester, {
    AttachSheetPolicy policy = const AttachSheetPolicy.desktop(),
    AttachPolicy attachPolicy = const AttachPolicy.desktop(),
    AttachLimits limits = const AttachLimits(),
    List<IntakeFile> files = const [],
    FileIntake? intake,
    SendOptionStore? store,
    content.RichText caption = content.RichText.empty,
    ConfirmBoxSlots slots = const ConfirmBoxSlots(),
    AttachPreparation? preparation,
    AttachSelection? selection,
    AttachEditor? editor,
    AttachSheetHost host = const AttachSheetHost(),
    IntakeItems? items,
    bool isReplacing = false,
    ConfirmBoxWords? Function(AttachItem item, {required bool asFile})?
    saveDenial,
    DropSource? dropSource,
    void Function(DropRefusal reason)? onDropRefused,
    content.KeyValueStore? hintStore,
    Future<AttachFacts> Function(AttachItem item)? readFacts,
    // Whether to wait until the box is open and at rest.
    bool settles = true,
    ChromePalette palette = const ChromePalette.light(),
    Size window = const Size(1200, 1600),
    Widget Function(Widget app)? wrap,
  }) async {
    tester.view
      ..physicalSize = window
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final box = ConfirmBoxController(
      policy: policy,
      selection:
          selection ?? AttachSelection(policy: attachPolicy, limits: limits),
      editor: editor,
      host: host,
      intake: intake ?? FakeFileIntake(),
      store: store,
      preparation: preparation,
      items: items,
      isReplacing: isReplacing,
      saveDenial: saveDenial,
      dropSource: dropSource,
      onDropRefused: (reason, _) => onDropRefused?.call(reason),
      hintStore: hintStore,
      readFacts: readFacts,
      initialCaption: caption,
    )..addFiles(files);
    addTearDown(box.dispose);
    final rig = ConfirmBoxRig._(tester, box);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ChromeThemeScope(
          palette: palette,
          child: ChromeStringsScope(
            strings: ChromeStringsPresets.english,
            child: wrap == null ? child! : wrap(child!),
          ),
        ),
        home: Builder(
          builder: (context) => Center(
            child: GestureDetector(
              key: const ValueKey('open'),
              behavior: HitTestBehavior.opaque,
              onTap: () async => rig.outcome = await ConfirmBox.show(
                context,
                controller: box,
                slots: slots,
              ),
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    if (settles) await tester.pumpAndSettle();
    return rig;
  }
}
