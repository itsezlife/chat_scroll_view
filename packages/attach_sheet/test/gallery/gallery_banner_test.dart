/// The banners over the library grid (some items allowed, the camera denied),
/// on the Gallery page and on the Files page's gallery level.
///
/// **Seam:** the pages in the paged sheet ([GalleryRig]) over mpx's fakes,
/// observed through where a banner stands as the grid scrolls, its press
/// feedback, and what its button asks of the library.
library;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_capture/testing.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

import 'gallery_rig.dart';

void main() {
  const android = AttachSheetPolicy.android();
  const ios = AttachSheetPolicy.ios();

  for (final (what, place, policy, access, camera, id) in [
    (
      'some items allowed, Android',
      GalleryPlace.page,
      android,
      LibraryAccess.partial,
      true,
      'partial',
    ),
    (
      'some items allowed, Android files',
      GalleryPlace.files,
      android,
      LibraryAccess.partial,
      true,
      'partial',
    ),
    (
      'some items allowed, iOS',
      GalleryPlace.page,
      ios,
      LibraryAccess.limited,
      true,
      'limited',
    ),
    (
      'some items allowed, iOS files',
      GalleryPlace.files,
      ios,
      LibraryAccess.limited,
      true,
      'limited',
    ),
    (
      'the camera denied, iOS',
      GalleryPlace.page,
      ios,
      LibraryAccess.full,
      false,
      'camera',
    ),
  ]) {
    final banner = GalleryRig.key('attach-gallery-banner-$id');
    final action = GalleryRig.key('attach-gallery-banner-$id-action');

    GalleryRig rigOf(WidgetTester tester, {int assets = 200}) => GalleryRig(
      tester,
      library: FakeMediaLibrary(assets: assets, access: access),
      place: place,
      policy: policy,
      sessions: FakeCameraSessions(allowed: camera),
    );

    testWidgets('$what: over the first row, scrolling away with it', (
      tester,
    ) async {
      final rig = rigOf(tester);
      await rig.open();
      expect(tester.getSize(banner).height, greaterThanOrEqualTo(64));
      expect(
        tester.getRect(GalleryRig.cell(0)).top,
        greaterThanOrEqualTo(tester.getRect(banner).bottom),
      );
      expectChromeText(tester, within: banner);

      // A drag on it raises the sheet, as one on the grid does.
      final words = tester.getRect(banner).centerLeft + const Offset(40, 0);
      await tester.dragFrom(words, const Offset(0, -300));
      await rig.run();
      expect(rig.controller.isExpanded, isTrue);
      await tester.dragFrom(const Offset(200, 500), const Offset(0, -200));
      await rig.run();
      expect(banner.hitTestable(), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$what: its button is the chrome\'s, a burst asks once', (
      tester,
    ) async {
      final rig = rigOf(tester);
      await rig.open();
      rig.expectInk(action);
      switch (id) {
        case 'limited':
          Finder row(String id) =>
              GalleryRig.key('chrome-menu-row-attach-menu-library-$id');
          // A second tap on the anchor closes a chrome menu, so a burst may
          // leave it closed: never two of them, and nothing asked.
          await rig.burst(action);
          await rig.run();
          expect(row('select-more').evaluate().length, lessThanOrEqualTo(1));
          expect(rig.library.manageSelectedCalls, 0);
          expect(rig.library.openSettingsCalls, 0);
          if (row('select-more').evaluate().isEmpty) {
            await tester.tap(action);
            await rig.run();
          }
          expect(row('select-more'), findsOneWidget);
          await tester.tap(row('select-more'));
          await rig.run();
          expect(rig.library.manageSelectedCalls, 1);
          expect(rig.library.openSettingsCalls, 0);

          await tester.tap(action);
          await rig.run();
          await tester.tap(row('change-settings'));
          await rig.run();
          expect(rig.library.openSettingsCalls, 1);
        case 'partial':
          await rig.burst(action);
          expect(rig.library.manageSelectedCalls, 1);
        case _:
          await rig.burst(action);
          expect(rig.library.openSettingsCalls, 1);
      }
    });

    testWidgets('$what: an empty album keeps it, its words clear of the bar', (
      tester,
    ) async {
      final rig = rigOf(tester, assets: 0);
      await rig.open();
      expect(banner, findsOneWidget);
      final text = GalleryRig.key('attach-gallery-access-text');
      await rig.expectMovesWith(text, [banner, text]);
    });
  }
}
