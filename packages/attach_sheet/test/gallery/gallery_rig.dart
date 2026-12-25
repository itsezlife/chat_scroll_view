import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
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

/// Where the library grid is met.
enum GalleryPlace {
  /// The Gallery page.
  page,

  /// The gallery level of the Files page.
  files,
}

/// The paged sheet over a scripted library, open at the grid of a
/// [GalleryPlace].
///
/// It never settles by itself: a spinner turns for ever.
final class GalleryRig {
  GalleryRig(
    this.tester, {
    required this.library,
    this.place = GalleryPlace.page,
    this.policy = const AttachSheetPolicy.android(),
    this.size = const Size(390, 844),
    this.limits = const AttachLimits(),
    this.capabilities,
    this.camera = true,
    this.picture,
    FakeCameraSessions? sessions,
  }) : sessions = sessions ?? FakeCameraSessions();

  static const FileRoot _root = FileRoot(
    id: FileRootId('gallery'),
    kind: FileRootKind.gallery,
    reach: FileReach.mediaLibrary(),
  );

  final WidgetTester tester;
  final FakeMediaLibrary library;
  final GalleryPlace place;
  final AttachSheetPolicy policy;
  final Size size;
  final AttachLimits limits;
  final AttachCapabilities? capabilities;
  final bool camera;
  final GalleryStatePicture? picture;
  final FakeCameraSessions sessions;
  final FakeFileIntake intake = FakeFileIntake();
  late final PagesRig sheet;

  static final Finder bar = find.byKey(const ValueKey('attach-sheet-bar'));
  static final Finder header = find.byKey(
    const ValueKey('attach-sheet-header'),
  );

  static Finder key(String key) => find.byKey(ValueKey(key));

  static Finder cell(int index) => find.byKey(
    ValueKey<MediaKey>(
      LibraryKeys.libraryKeyOf(FakeMediaLibrary.assetAt(index)),
    ),
  );

  AttachSheetController get controller =>
      AttachSheetController.of(tester.element(bar));

  Future<void> open() async {
    final source = FakeFileSource()..addRoot(_root);
    final clock = PlaybackClock(ticks: ManualPlaybackTickSource());
    final scope = AssetCacheScope(producer: FakeAssetProducer(), clock: clock);
    addTearDown(() async {
      scope.dispose();
      clock.dispose();
      await source.dispose();
      await library.dispose();
    });
    sheet = await PagesRig.open(
      tester,
      policy: policy,
      size: size,
      limits: limits,
      capabilities: capabilities,
      viewBottomPadding: true,
      settle: false,
      initial: switch (place) {
        GalleryPlace.page => AttachPageId.gallery,
        GalleryPlace.files => AttachPageId.files,
      },
      wrap: (app) => AssetCacheProvider(scope: scope, child: app),
      pages: [
        GalleryPage.create(
          library: library,
          camera: camera
              ? GalleryCamera(
                  sessions: sessions,
                  outputDirectory: '/tmp',
                  cache: CaptureCache(store: MemoryBytesCache()),
                  systemCamera: intake,
                )
              : null,
          statePicture: picture,
          label: 'Gallery',
          icon: const SizedBox(width: 24, height: 24),
        ),
        FilesPage.create(
          source: source,
          intake: intake,
          library: library,
          galleryPicture: picture,
          label: 'File',
          icon: const SizedBox(width: 24, height: 24),
        ),
      ],
    );
    await run();
    if (place == GalleryPlace.files) {
      final root = find.descendant(
        of: key('attach-files-browser'),
        matching: find.textContaining('Gallery'),
      );
      if (root.evaluate().isEmpty) return;
      await tester.tap(root);
      await run();
    }
  }

  /// A second of frames.
  Future<void> run() async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// That every one of [parts] stands between what is pinned over the page
  /// and the sheet's bar.
  void expectWhole(List<Finder> parts, String when) {
    final sheetTop = tester.getRect(key('attach-sheet')).top;
    final top = switch (controller.pinned.value) {
      > 0 when header.evaluate().isNotEmpty => tester.getRect(header).bottom,
      _ => sheetTop,
    };
    final bottom = tester.getRect(bar).top;
    for (final part in parts) {
      final rect = tester.getRect(part);
      expect(rect.top, greaterThanOrEqualTo(top), reason: '$when: $part');
      expect(rect.bottom, lessThanOrEqualTo(bottom), reason: '$when: $part');
    }
  }

  /// That [parts] are whole at rest, that a drag from [grip] raises the
  /// sheet, that they are whole there, and that one back lowers it with the
  /// finger. A sheet the page itself raised (a level whose header shows only
  /// at the top) is met raised.
  Future<void> expectMovesWith(Finder grip, List<Finder> parts) async {
    if (!controller.isExpanded) {
      expectWhole(parts, 'at rest');
      await tester.drag(grip, const Offset(0, -300), warnIfMissed: false);
      await run();
    }
    expect(controller.isExpanded, isTrue);
    expectWhole(parts, 'raised');
    final before = controller.top.value;
    final finger = await tester.startGesture(tester.getCenter(grip));
    await finger.moveBy(const Offset(0, 40));
    await finger.moveBy(const Offset(0, 60));
    await tester.pump();
    expect(controller.top.value, greaterThan(before));
    await finger.up();
    await run();
  }

  /// Taps [target] five times within a tenth of a second.
  Future<void> burst(Finder target) async {
    final at = tester.getCenter(target);
    for (var i = 0; i < 5; i++) {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// That [target] presses with the chrome's ink.
  void expectInk(Finder target) => expect(
    find.descendant(
      of: target,
      matching: find.byType(ChromeInk),
      matchRoot: true,
    ),
    findsOneWidget,
  );
}
