/// The editor in the attach sheet: the entry in the Gallery's viewer, the
/// edited photo in the grid, and a send or a close that waits for it.
library;

import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' show RichText;
import 'package:content_model/testing.dart' show FakeKeyValueStore;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_ui/mpx_ui.dart';

import '../page/pages_rig.dart';
import 'attach_edit_driver.dart';

final _photo = FakeMediaLibrary.assetAt(0);
final AttachItem _item = AttachPickerSelection.itemOf(_photo);

Finder get _cell =>
    find.byKey(ValueKey<MediaKey>(LibraryKeys.libraryKeyOf(_photo)));

Finder _tool(String label) => find.byWidgetPredicate(
  (widget) => widget is EditorPress && widget.label == label,
);

final class _Sheet {
  _Sheet(this.driver, this.editor, this.rig, this._producer);

  final AttachEditDriver driver;
  final AttachEditor editor;
  final PagesRig rig;
  final FakeAssetProducer _producer;
  final Set<FakeAssetAttempt> _shown = {};

  WidgetTester get tester => driver.tester;

  static Future<_Sheet> open(
    WidgetTester tester, {
    AttachEditDriver? driver,
    AttachSheetHost host = const AttachSheetHost(),
    int lostEdits = 0,
  }) async {
    final d = driver ?? await AttachEditDriver.create(tester);
    final editor = d.editor(lostEdits: lostEdits);
    final producer = FakeAssetProducer();
    final clock = PlaybackClock(ticks: ManualPlaybackTickSource());
    final scope = AssetCacheScope(producer: producer, clock: clock);
    addTearDown(() {
      scope.dispose();
      clock.dispose();
    });
    final rig = await PagesRig.open(
      tester,
      policy: const AttachSheetPolicy.android(),
      selection: d.selection,
      editor: editor,
      host: host,
      wrap: (app) => AssetCacheProvider(scope: scope, child: app),
      pages: [
        GalleryPage.create(
          library: d.library,
          label: 'Gallery',
          icon: const SizedBox(width: 24, height: 24),
        ),
      ],
    );
    return _Sheet(d, editor, rig, producer);
  }

  Future<void> until(bool Function() condition) => driver.until(() {
    for (final attempt in _producer.attempts.toList()) {
      if (_shown.add(attempt) && !attempt.isCancelled) {
        attempt.advance(AssetStage.full);
      }
    }
    return condition();
  });

  Future<void> frames([int count = 20]) async {
    var left = count;
    await until(() => left-- == 0);
  }

  /// Opens the photo in the viewer and draws on it; the tool stays up.
  Future<void> drawInViewer() async {
    await tester.tap(_cell);
    await frames(40);
    await tester.tap(_tool('Draw').hitTestable());
    await until(() => driver.isInTool(editor));
    driver.surfaceOf(editor).session.paint
      ..addShape(PaintShapeKind.ellipse)
      ..releaseShape();
    await tester.pump();
  }

  AttachSendController get sendController => tester
      .widget<GalleryView>(find.byType(GalleryView, skipOffstage: false))
      .panel;

  Finder get send => find.byKey(const ValueKey('attach-send')).hitTestable();
}

/// Lets everything go, noting how many items it was asked about.
final class _Discards extends AttachSheetHost {
  late AttachSelection selection;
  final List<int> asked = [];

  @override
  Future<bool> confirmDiscard(
    BuildContext context,
    AttachDiscardWording wording,
  ) async {
    asked.add(selection.items.where((item) => item.isEdited).length);
    return true;
  }
}

/// Notes what the sheet tells, and whether it was up by then.
final class _Told extends AttachSheetHost {
  final List<(AttachInteraction, bool)> told = [];

  @override
  void interaction(AttachInteraction interaction) =>
      told.add((interaction, find.byType(AttachSheet).evaluate().isNotEmpty));
}

void main() {
  testWidgets('edits that did not come back with the draft are told once, over '
      'the sheet', (tester) async {
    final host = _Told();
    final s = await _Sheet.open(tester, host: host, lostEdits: 2);
    await s.frames();
    expect(host.told, [(const AttachInteraction.editsLost(items: 2), true)]);
  });

  testWidgets('the viewer has the tools, an accepted edit is drawn in the '
      'grid with its number, and the sheet sends it', (tester) async {
    final s = await _Sheet.open(tester);
    await s.drawInViewer();
    expectChromeText(tester);
    s.driver.surfaceOf(s.editor).accept();
    await s.until(() => !s.editor.isBusy);
    final edited = s.rig.selection.items.single;
    expect(edited.isEdited, isTrue);

    await tester.binding.handlePopRoute();
    await s.frames(40);
    final cell = tester.widget<LibraryGridCell>(_cell);
    expect(cell.order, 1);
    expect(cell.edited?.key.encoded, edited.derived!.thumbnailKey);

    s.rig.selection.caption = const RichText.plain('look');
    await tester.tap(s.send);
    await s.until(() => s.rig.outcome != null);
    final request = (s.rig.outcome! as AttachOutcome$Send).request;
    expect(request.items, [edited]);
    expect(request.caption, const RichText.plain('look'));
  });

  testWidgets(
    "without a host's skin the viewer's tools have the form of the platform",
    (tester) async {
      final s = await _Sheet.open(tester);
      await s.drawInViewer();
      final isDesktop = switch (defaultTargetPlatform) {
        TargetPlatform.macOS ||
        TargetPlatform.windows ||
        TargetPlatform.linux => true,
        _ => false,
      };
      expect(
        find.byType(EditorWindowDrawBar),
        isDesktop ? findsOneWidget : findsNothing,
      );
      expect(
        find.byType(EditorModeBar),
        isDesktop ? findsNothing : findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      s.driver.surfaceOf(s.editor).accept();
      await s.until(() => !s.editor.isBusy);
      await s.frames(40);
      await tester.pump(const Duration(seconds: 1));
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    }),
  );

  testWidgets('a send while the edit is still being made goes once it is, '
      'with the edit, however often it is pressed', (tester) async {
    final s = await _Sheet.open(tester);
    await s.drawInViewer();
    s.driver.encoder.inner.hold = true;
    s.driver.surfaceOf(s.editor).accept();
    await s.until(() => s.driver.encoder.inner.requests.isNotEmpty);
    expect(s.sendController.send(), isFalse);
    expect(s.sendController.isWaiting.value, isTrue);
    expect(s.sendController.send(), isFalse);
    await s.frames();
    expect(s.rig.outcome, isNull);

    s.driver.encoder.inner
      ..hold = false
      ..answerHeld();
    await s.until(() => s.rig.outcome != null);
    final request = (s.rig.outcome! as AttachOutcome$Send).request;
    expect(request.items.single.isEdited, isTrue);
    expect(request.items.single.id, _item.id);
  });

  testWidgets('an edit that cannot be made sends nothing', (tester) async {
    final s = await _Sheet.open(tester);
    await s.drawInViewer();
    s.driver.encoder.inner
      ..hold = true
      ..failure = const PixelEncodeFailed('disk');
    s.driver.surfaceOf(s.editor).accept();
    await s.until(() => s.driver.encoder.inner.requests.isNotEmpty);
    s.sendController.send();
    s.driver.encoder.inner
      ..hold = false
      ..answerHeld();
    await s.until(() => !s.sendController.isWaiting.value);
    await s.frames();
    expect(s.rig.outcome, isNull);
    expect(s.rig.selection.isEmpty, isTrue);
    // The page goes with its tool open, which is told: let that pass too.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('a close waits for the edit too: the question what to discard '
      'counts it', (tester) async {
    final host = _Discards();
    final s = await _Sheet.open(tester, host: host);
    host.selection = s.rig.selection;
    await s.drawInViewer();
    s.driver.encoder.inner.hold = true;
    s.driver.surfaceOf(s.editor).accept();
    await s.until(() => s.driver.encoder.inner.requests.isNotEmpty);
    final sheet = AttachSheetController.of(
      tester.element(find.byType(GalleryView, skipOffstage: false)),
    );
    unawaited(sheet.requestDismiss());
    unawaited(sheet.requestDismiss());
    await s.frames();
    expect(host.asked, isEmpty);
    s.driver.encoder.inner
      ..hold = false
      ..answerHeld();
    await s.until(() => s.rig.outcome != null);
    expect(host.asked, [1]);
    expect(s.rig.outcome, isA<AttachOutcome$Cancelled>());
  });

  testWidgets('a draft reopened after the process ended shows its edit in '
      'the grid', (tester) async {
    final d = await AttachEditDriver.create(tester);
    final storage = FakeKeyValueStore();
    AttachDraftSession session() => AttachDraftSession(
      store: AttachDraftStore(storage, files: d.files.drafts),
      files: d.files,
      chatKey: 'c1',
    );
    final first = d.editor();
    session().follow(d.selection);
    await d.edit(first, _photo);
    await d.real(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    final edited = d.selection.items.single;

    // Nothing of the first run is told: the process ended.
    d.selection = AttachSelection(
      policy: const AttachPolicy.android(),
      limits: const AttachLimits(),
    );
    final draft = await d.real(() => session().read());
    d.selection.restoreDraft(draft!);
    final s = await _Sheet.open(tester, driver: d);

    expect(s.rig.selection.items, [edited]);
    final cell = tester.widget<LibraryGridCell>(_cell);
    expect(cell.order, 1);
    expect(cell.edited?.key.encoded, edited.derived!.thumbnailKey);
  });
}
