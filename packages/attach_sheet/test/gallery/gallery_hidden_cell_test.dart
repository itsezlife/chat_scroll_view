/// The veil over a grid cell whose item goes hidden: how it fades, what a tap
/// on it does, and what it costs.
///
/// **Seam:** the Gallery page in its sheet over a scripted library, the
/// selection's own `spoiler` toggled as the menu does; the veils in the grid.
library;

import 'dart:ui' as ui;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_ui/mpx_ui.dart';

import '../page/pages_rig.dart';

void main() {
  late FakeMediaLibrary library;
  late FakeAssetProducer producer;
  late AssetCacheScope scope;

  setUp(() {
    library = FakeMediaLibrary(assets: 300);
    producer = FakeAssetProducer();
    scope = AssetCacheScope(producer: producer);
  });
  tearDown(() async {
    scope.dispose();
    await library.dispose();
  });

  const android = AttachSheetPolicy.android();
  const ios = AttachSheetPolicy.ios();
  const step = Duration(milliseconds: 50);

  Future<PagesRig> open(
    WidgetTester tester, {
    AttachSheetPolicy policy = android,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
  }) async {
    final rig = await PagesRig.open(
      tester,
      policy: policy,
      wrap: (app) => AssetCacheProvider(
        scope: scope,
        child: ChromeMotionScope(speed: speed, child: app),
      ),
      pages: [
        GalleryPage.create(
          library: library,
          label: 'Gallery',
          icon: const SizedBox(width: 24, height: 24),
        ),
        rowsPage('files'),
      ],
    );
    await tester.pumpAndSettle();
    for (final attempt in [...producer.attempts]) {
      attempt.advance(AssetStage.full);
    }
    await tester.pumpAndSettle();
    return rig;
  }

  AttachItemId idOf(int index) =>
      AttachPickerSelection.idOf(FakeMediaLibrary.assetAt(index).id);
  Finder cell(int index) => find.byKey(
    ValueKey<MediaKey>(
      LibraryKeys.libraryKeyOf(FakeMediaLibrary.assetAt(index)),
    ),
  );
  Finder veil(int index) =>
      find.byKey(ValueKey('attach-gallery-hidden-${idOf(index)}'));
  double opacityOf(WidgetTester tester, int index) =>
      tester.widget<MediaSpoilerVeil>(veil(index)).opacity.value;

  Future<void> pick(WidgetTester tester, PagesRig rig, int count) async {
    for (var i = 0; i < count; i++) {
      rig.selection.toggle(
        AttachPickerSelection.itemOf(FakeMediaLibrary.assetAt(i)),
      );
    }
    await tester.pumpAndSettle();
  }

  void hide(PagesRig rig, {bool hidden = true}) {
    for (final item in rig.selection.items.toList()) {
      rig.selection.update(item.id, (i) => i.copyWith(spoiler: hidden));
    }
  }

  Future<void> run(WidgetTester tester, Duration duration) async {
    for (var at = Duration.zero; at < duration; at += step) {
      await tester.pump(step);
    }
  }

  for (final (name, policy, look, toggle) in [
    (
      'Android',
      android,
      const MediaSpoilerLook.android(),
      const Duration(milliseconds: 250),
    ),
    (
      'iOS',
      ios,
      const MediaSpoilerLook.ios(),
      const Duration(milliseconds: 200),
    ),
  ]) {
    testWidgets('$name: a veil fades in over the picked cells as they are '
        'hidden, and out as they are shown', (tester) async {
      final rig = await open(tester, policy: policy);
      await pick(tester, rig, 2);
      expect(find.byType(MediaSpoilerVeil), findsNothing);

      hide(rig);
      await tester.pump();
      expect(find.byType(MediaSpoilerVeil), findsNWidgets(2));
      expect(opacityOf(tester, 0), 0);
      await tester.pump(toggle ~/ 2);
      expect(opacityOf(tester, 0), inExclusiveRange(0, 1));
      await tester.pump(toggle ~/ 2);
      expect(opacityOf(tester, 0), 1);
      expect(tester.widget<MediaSpoilerVeil>(veil(0)).look, look);

      hide(rig, hidden: false);
      await tester.pump();
      await tester.pump(toggle ~/ 2);
      expect(opacityOf(tester, 0), inExclusiveRange(0, 1));
      await tester.pump(toggle ~/ 2 + const Duration(milliseconds: 1));
      await tester.pump();
      expect(find.byType(MediaSpoilerVeil), findsNothing);
    });
  }

  testWidgets('a cell scrolled in hidden has its veil at once', (tester) async {
    final rig = await open(tester);
    rig.selection.toggle(
      AttachPickerSelection.itemOf(FakeMediaLibrary.assetAt(200)),
    );
    hide(rig);
    await tester.pump();
    final grid = tester.widget<LibraryGrid>(find.byType(LibraryGrid));
    final stride =
        tester.getTopLeft(cell(3)).dy - tester.getTopLeft(cell(0)).dy;
    grid.controller!.jumpTo(stride * (200 ~/ 3));
    // Its page is read first.
    await tester.pump();
    await tester.pump();
    expect(opacityOf(tester, 200), 1);
  });

  testWidgets('an instant speed shows and removes it at once, still', (
    tester,
  ) async {
    final rig = await open(tester, speed: ChromeMotionSpeed.instant);
    await pick(tester, rig, 1);
    hide(rig);
    await tester.pump();
    expect(opacityOf(tester, 0), 1);
    await tester.pumpAndSettle();
    hide(rig, hidden: false);
    await tester.pump();
    expect(find.byType(MediaSpoilerVeil), findsNothing);
  });

  testWidgets('the veil takes the size the cell gives its picked picture', (
    tester,
  ) async {
    final rig = await open(tester);
    await pick(tester, rig, 1);
    hide(rig);
    await run(tester, const Duration(milliseconds: 300));
    final whole = tester.getRect(cell(0));
    final scale = android.libraryGrid.selectedImageScale;
    final drawn = tester.getRect(veil(0));
    expect((drawn.center - whole.center).distance, lessThan(0.01));
    expect(drawn.width, moreOrLessEquals(whole.width * scale, epsilon: 0.1));
  });

  testWidgets('all move by one ticker, and make no image while they stand', (
    tester,
  ) async {
    final rig = await open(tester);
    await pick(tester, rig, 6);
    hide(rig);
    await run(tester, const Duration(milliseconds: 500));
    expect(tester.binding.transientCallbackCount, 1);
    var made = 0;
    ui.Image.onCreate = (_) => made++;
    addTearDown(() => ui.Image.onCreate = null);
    await run(tester, const Duration(milliseconds: 500));
    expect(made, 0);
  });

  testWidgets('nothing moves once they are scrolled away, nor with the sheet '
      'closed', (tester) async {
    final rig = await open(tester);
    await pick(tester, rig, 3);
    hide(rig);
    await run(tester, const Duration(milliseconds: 500));
    expect(tester.binding.hasScheduledFrame, isTrue);

    final grid = tester.widget<LibraryGrid>(find.byType(LibraryGrid));
    // Past the edge, but within what the grid keeps built.
    grid.controller!.jumpTo(450);
    await run(tester, const Duration(milliseconds: 500));
    expect(find.byType(MediaSpoilerVeil, skipOffstage: false), findsWidgets);
    expect(tester.binding.hasScheduledFrame, isFalse);

    grid.controller!.jumpTo(0);
    await run(tester, const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(tester.binding.transientCallbackCount, 0);
  });

  final viewer = find.byType(MediaViewer);

  testWidgets('Android: a tap on a hidden cell uncovers it, then opens the '
      'viewer, once for a burst; the veil is back after it closed', (
    tester,
  ) async {
    final rig = await open(tester);
    await pick(tester, rig, 2);
    hide(rig);
    await run(tester, const Duration(milliseconds: 500));

    final at = tester.getCenter(cell(0));
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 20));
    }
    // Another hidden cell waits too.
    await tester.tapAt(tester.getCenter(cell(1)));
    await tester.pump(const Duration(milliseconds: 20));
    expect(viewer, findsNothing);
    expect(opacityOf(tester, 0), inExclusiveRange(0, 1));
    expect(opacityOf(tester, 1), 1);

    await run(tester, const Duration(milliseconds: 1500));
    expect(viewer, findsOneWidget);

    await tester.binding.handlePopRoute();
    await run(tester, const Duration(milliseconds: 1500));
    expect(viewer, findsNothing);
    expect(opacityOf(tester, 0), 1);
  });

  testWidgets('iOS: a tap on a hidden cell opens the viewer at once', (
    tester,
  ) async {
    final rig = await open(tester, policy: ios);
    await pick(tester, rig, 1);
    hide(rig);
    await run(tester, const Duration(milliseconds: 500));
    await tester.tapAt(tester.getCenter(cell(0)));
    await tester.pump();
    await tester.pump();
    expect(viewer, findsOneWidget);
    await run(tester, const Duration(milliseconds: 1500));
    await tester.binding.handlePopRoute();
    await run(tester, const Duration(milliseconds: 1500));
    expect(opacityOf(tester, 0), 1);
  });

  testWidgets('a cell scrolled off before its viewer opened opens none, and '
      'the next tap does', (tester) async {
    final rig = await open(tester);
    await pick(tester, rig, 1);
    hide(rig);
    await run(tester, const Duration(milliseconds: 500));
    await tester.tapAt(tester.getCenter(cell(0)));
    await tester.pump(const Duration(milliseconds: 50));
    final grid = tester.widget<LibraryGrid>(find.byType(LibraryGrid));
    grid.controller!.jumpTo(4000);
    await run(tester, const Duration(milliseconds: 500));
    expect(viewer, findsNothing);
    grid.controller!.jumpTo(0);
    await run(tester, const Duration(milliseconds: 300));
    expect(opacityOf(tester, 0), 1);
    await tester.tapAt(tester.getCenter(cell(0)));
    await run(tester, const Duration(milliseconds: 500));
    expect(viewer, findsOneWidget);
  });

  testWidgets('the preview of the picks hides them too, and the grid under it '
      'moves nothing', (tester) async {
    final rig = await open(tester);
    await pick(tester, rig, 3);
    hide(rig);
    await run(tester, const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('attach-selection-header-tap')));
    await run(tester, const Duration(milliseconds: 800));
    final preview = find.byType(PickerSelectionPreview);
    expect(
      find.descendant(of: preview, matching: find.byType(MediaSpoilerVeil)),
      findsNWidgets(3),
    );
    expect(tester.binding.transientCallbackCount, 1);
    // Shown again there: the veils fade.
    hide(rig, hidden: false);
    await run(tester, const Duration(milliseconds: 400));
    expect(find.byType(MediaSpoilerVeil), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
