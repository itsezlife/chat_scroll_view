/// The states without a grid: the library denied, restricted or empty, on the
/// Gallery page and on the Files page's gallery level, by both presets.
///
/// **Seam:** `GalleryPage.create` and `FilesPage.create` in the paged sheet
/// ([PagesRig]) over mpx's fakes, observed through where the state stands,
/// what a drag on it does to the sheet, and what its buttons ask of the
/// library and the camera.
library;

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_capture/testing.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

import '../page/pages_rig.dart';

const _root = FileRoot(
  id: FileRootId('gallery'),
  kind: FileRootKind.gallery,
  reach: FileReach.mediaLibrary(),
);

const _phones = [Size(360, 640), Size(390, 844)];

/// Where the state is met.
enum _Place { page, files }

void main() {
  final state = find.byKey(const ValueKey('attach-gallery-access'));
  final bar = find.byKey(const ValueKey('attach-sheet-bar'));
  final allow = find.byKey(const ValueKey('attach-gallery-allow-access'));
  final camera = find.byKey(const ValueKey('attach-gallery-open-camera'));
  final tile = find.byKey(const ValueKey('attach-gallery-camera-tile'));
  final title = find.byKey(const ValueKey('attach-gallery-access-title'));
  final text = find.byKey(const ValueKey('attach-gallery-access-text'));

  // Every part of the state there is.
  List<Finder> parts() => [
    for (final part in [tile, title, text, allow, camera])
      if (part.evaluate().isNotEmpty) part,
  ];

  late FakeMediaLibrary library;
  late FakeFileIntake intake;

  Future<PagesRig> open(
    WidgetTester tester, {
    required _Place place,
    AttachSheetPolicy policy = const AttachSheetPolicy.android(),
    Size size = const Size(390, 844),
    LibraryAccess access = LibraryAccess.denied,
    AttachLimits limits = const AttachLimits(),
    bool selected = false,
  }) async {
    library = FakeMediaLibrary(access: access);
    intake = FakeFileIntake();
    final source = FakeFileSource()..addRoot(_root);
    final clock = PlaybackClock(ticks: ManualPlaybackTickSource());
    final scope = AssetCacheScope(producer: FakeAssetProducer(), clock: clock);
    addTearDown(() async {
      scope.dispose();
      clock.dispose();
      await source.dispose();
      await library.dispose();
    });
    final rig = await PagesRig.open(
      tester,
      policy: policy,
      size: size,
      limits: limits,
      viewBottomPadding: true,
      initial: switch (place) {
        _Place.page => AttachPageId.gallery,
        _Place.files => AttachPageId.files,
      },
      wrap: (app) => AssetCacheProvider(scope: scope, child: app),
      pages: [
        GalleryPage.create(
          library: library,
          camera: GalleryCamera(
            sessions: FakeCameraSessions(),
            outputDirectory: '/tmp',
            cache: CaptureCache(store: MemoryBytesCache()),
            systemCamera: intake,
          ),
          label: 'Gallery',
          icon: const SizedBox(width: 24, height: 24),
        ),
        FilesPage.create(
          source: source,
          intake: intake,
          library: library,
          label: 'File',
          icon: const SizedBox(width: 24, height: 24),
        ),
      ],
    );
    if (selected) {
      rig.selection.toggle(AttachItems.file('f'));
      await tester.pumpAndSettle();
    }
    if (place == _Place.files) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('attach-files-browser')),
          matching: find.textContaining('Gallery'),
        ),
      );
      await tester.pumpAndSettle();
    }
    return rig;
  }

  AttachSheetController sheet(WidgetTester tester) =>
      AttachSheetController.of(tester.element(state));

  // The lowest edge of what is pinned over the page's top, drawn or not.
  double topCovered(WidgetTester tester) {
    var covered = tester.getRect(state).top;
    if (sheet(tester).pinned.value == 0) return covered;
    final pinned = find.byKey(const ValueKey('attach-sheet-header'));
    if (pinned.evaluate().isNotEmpty) {
      final bottom = tester.getRect(pinned).bottom;
      if (bottom > covered) covered = bottom;
    }
    return covered;
  }

  void expectWhole(WidgetTester tester, String when) {
    final top = topCovered(tester);
    final bottom = tester.getRect(bar).top;
    expect(parts(), isNotEmpty, reason: when);
    for (final part in parts()) {
      final rect = tester.getRect(part);
      expect(rect.top, greaterThanOrEqualTo(top), reason: '$when: $part');
      expect(rect.bottom, lessThanOrEqualTo(bottom), reason: '$when: $part');
      expect(part.hitTestable(), findsOneWidget, reason: '$when: $part');
    }
  }

  for (final place in _Place.values) {
    for (final (name, policy) in [
      ('Android', const AttachSheetPolicy.android()),
      ('iOS', const AttachSheetPolicy.ios()),
    ]) {
      group('$name, ${place.name}:', () {
        for (final access in [
          LibraryAccess.denied,
          LibraryAccess.restricted,
          // An empty album.
          LibraryAccess.full,
        ]) {
          for (final size in _phones) {
            for (final selected in [false, true]) {
              testWidgets('${access.name} at ${size.width}x${size.height}'
                  '${selected ? ', over the panel' : ''}: whole, at rest and '
                  'raised', (tester) async {
                await open(
                  tester,
                  place: place,
                  policy: policy,
                  size: size,
                  access: access,
                  selected: selected,
                );
                expectWhole(tester, 'as opened');
                expectChromeText(tester, within: state);

                await tester.drag(text, const Offset(0, -300));
                await tester.pumpAndSettle();
                expect(sheet(tester).isExpanded, isTrue);
                expectWhole(tester, 'raised');

                // Back down with the finger, not closed.
                final moved = sheet(tester).top.value;
                final finger = await tester.startGesture(
                  tester.getCenter(text),
                );
                await finger.moveBy(const Offset(0, 40));
                await finger.moveBy(const Offset(0, 60));
                await tester.pump();
                expect(sheet(tester).top.value, greaterThan(moved));
                await finger.up();
                await tester.pumpAndSettle();
              });
            }
          }
        }

        testWidgets('on a short screen with large text a drag brings each '
            'button clear of the bar', (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await open(
            tester,
            place: place,
            policy: policy,
            size: const Size(360, 480),
          );
          final last = parts().last;
          for (var i = 0; i < 12; i++) {
            if (tester.getRect(last).bottom <= tester.getRect(bar).top) break;
            await tester.dragFrom(
              tester.getTopLeft(state) + const Offset(12, 90),
              const Offset(0, -60),
            );
            await tester.pumpAndSettle();
          }
          expect(
            tester.getRect(last).bottom,
            lessThanOrEqualTo(tester.getRect(bar).top),
          );
          await tester.tap(allow);
          await tester.pumpAndSettle();
          expect(library.openSettingsCalls, 1);
        });

        testWidgets('every button presses with ink', (tester) async {
          await open(tester, place: place, policy: policy);
          for (final button in [
            allow,
            for (final part in [camera, tile])
              if (part.evaluate().isNotEmpty) part,
          ]) {
            expect(
              find.descendant(
                of: button,
                matching: find.byType(ChromeInk),
                matchRoot: true,
              ),
              findsOneWidget,
            );
          }
        });

        testWidgets('a burst on the access button asks once, and it asks '
            'again later', (tester) async {
          await open(tester, place: place, policy: policy);
          for (var i = 0; i < 5; i++) {
            await tester.tap(allow);
            await tester.pump(const Duration(milliseconds: 20));
          }
          expect(library.openSettingsCalls, 1);
          await tester.pump(const Duration(seconds: 1));
          await tester.tap(allow);
          await tester.pumpAndSettle();
          expect(library.openSettingsCalls, 2);
        });

        testWidgets('access given in the settings brings the grid', (
          tester,
        ) async {
          await open(tester, place: place, policy: policy);
          library.insert([
            for (var i = 0; i < 3; i++) FakeMediaLibrary.assetAt(i),
          ]);
          library.setAccess(LibraryAccess.full);
          await tester.pumpAndSettle();
          expect(state, findsNothing);
          expect(
            find.byKey(
              ValueKey<MediaKey>(
                LibraryKeys.libraryKeyOf(FakeMediaLibrary.assetAt(0)),
              ),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        });
      });
    }
  }

  for (final (name, policy, button) in [
    ('Android', const AttachSheetPolicy.android(), camera),
    ('iOS', const AttachSheetPolicy.ios(), tile),
  ]) {
    testWidgets('$name: a burst on the camera of the denied state opens it '
        'once', (tester) async {
      await open(tester, place: _Place.page, policy: policy);
      for (var i = 0; i < 5; i++) {
        await tester.tap(button);
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
      expect(intake.captureRequests, hasLength(1));
    });
  }

  testWidgets('the Files page offers no camera', (tester) async {
    await open(tester, place: _Place.files);
    expect(allow, findsOneWidget);
    expect(camera, findsNothing);
    expect(tile, findsNothing);
  });

  testWidgets('media the host does not allow says so where the sheet shows '
      'it, and scrolls with the sheet', (tester) async {
    await open(
      tester,
      place: _Place.page,
      access: LibraryAccess.full,
      limits: const AttachLimits(allowedKinds: {AttachKind.file}),
    );
    expectWhole(tester, 'as opened');
    await tester.drag(text, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(sheet(tester).isExpanded, isTrue);
    expectWhole(tester, 'raised');
  });
}
