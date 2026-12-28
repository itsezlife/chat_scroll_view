/// The album switcher's list in the sheet's classic menu: dropped from the
/// switcher at its start, a row per album with its cover, name and count,
/// opened by a tap or by a press slid down out of the switcher.
///
/// **Seam:** a `LibraryAlbumSwitcher` whose `presentMenu` is
/// [AttachMenu.presentAlbums], over a real navigator.
library;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_ui/mpx_ui.dart';

const _labels = LibraryPickerLabels(
  allMedia: 'All media',
  allPhotos: 'All photos',
  allVideos: 'All videos',
  cameraAlbum: 'Camera',
  favourites: 'Favourites',
  empty: 'No photos yet',
  failed: 'Could not read the photos',
  retry: 'Try again',
  deniedTitle: 'Access to media',
  deniedText: 'Allow access to your photos and videos.',
  allowAccess: 'Allow access',
  openSettings: 'Open Settings',
  camera: 'Camera',
  restricted: 'Access is restricted',
  limitedText: 'You allowed some photos',
  manage: 'Manage',
  selectMore: 'Select more photos',
  changeSettings: 'Change settings',
  partialText: 'You allowed some photos and videos',
  cameraDeniedText: 'Allow camera access',
);

const _all = LibraryAlbum(
  id: LibraryAlbumId('all'),
  kind: LibraryAlbumKind.allMedia,
  title: '',
  count: 120,
);
const _screenshots = LibraryAlbum(
  id: LibraryAlbumId('shots'),
  kind: LibraryAlbumKind.user,
  title: 'Screenshots',
  count: 7,
);

void main() {
  late List<LibraryAlbum> chosen;
  final switcher = find.byKey(const ValueKey('mpx-album-switcher'));
  Finder row(LibraryAlbum album) =>
      find.byKey(ChromeMenuRow.keyOf('attach-album-${album.id.value}'));

  Future<void> pump(WidgetTester tester) async {
    chosen = [];
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.light(),
          child: ChromeTextRoot(child: child!),
        ),
        home: Align(
          alignment: const Alignment(-0.8, -0.8),
          child: LibraryAlbumSwitcher(
            albums: const [_all, _screenshots],
            selected: _all,
            onSelected: chosen.add,
            labels: _labels,
            presentMenu: AttachMenu.presentAlbums,
          ),
        ),
      ),
    );
  }

  testWidgets('a tap drops the list from the switcher\'s start: cover, name '
      'and count per album', (tester) async {
    await pump(tester);
    await tester.tap(switcher);
    await tester.pumpAndSettle();

    expect(row(_all), findsOneWidget);
    expect(
      find.descendant(of: row(_all), matching: find.text('All media')),
      findsOneWidget,
    );
    expect(find.text('120'), findsOneWidget);
    expect(find.text('Screenshots'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    // An album without a cover: the picture icon, 18, on a tile of the same
    // size.
    final icon = find.descendant(
      of: row(_all),
      matching: find.byType(ChromeIcon),
    );
    expect(tester.widget<ChromeIcon>(icon).size, 18);
    final cover = tester.getRect(
      find.ancestor(of: icon, matching: find.byType(DecoratedBox)).first,
    );
    // The count 6 after the name, 1.6 below its middle.
    final name = tester.getRect(find.text('Screenshots'));
    final count = tester.getRect(find.text('7'));
    expect(count.left - name.right, closeTo(6, 0.01));
    expect(count.center.dy - name.center.dy, closeTo(1.6, 0.6));
    expect(cover.size, const Size.square(30));
    expect(cover.left - tester.getRect(row(_all)).left, 16);
    // Over the switcher, lined up with its start.
    final anchor = tester.getRect(switcher);
    expect(tester.getRect(row(_all)).left, closeTo(anchor.left, 1));
    expect(tester.getRect(row(_all)).top, lessThan(anchor.bottom));
    expectChromeText(tester);

    await tester.tap(row(_screenshots));
    await tester.pumpAndSettle();
    expect(chosen, [_screenshots]);
    expect(row(_screenshots), findsNothing);
  });

  testWidgets('the album shown is no switch', (tester) async {
    await pump(tester);
    await tester.tap(switcher);
    await tester.pumpAndSettle();
    await tester.tap(row(_all));
    await tester.pumpAndSettle();
    expect(chosen, isEmpty);
  });

  testWidgets('a burst of taps on the switcher opens one list and switches '
      'nothing', (tester) async {
    await pump(tester);
    final at = tester.getCenter(switcher);
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    expect(row(_all).evaluate().length, lessThanOrEqualTo(1));
    expect(chosen, isEmpty);
  });

  testWidgets('a press slid down out of the switcher onto an album and '
      'lifted switches to it', (tester) async {
    await pump(tester);
    final anchor = tester.getRect(switcher);
    final press = await tester.startGesture(anchor.center);
    await press.moveTo(anchor.bottomCenter + const Offset(0, 4));
    await tester.pumpAndSettle();
    expect(row(_screenshots), findsOneWidget);

    await press.moveTo(tester.getCenter(row(_screenshots)));
    await tester.pump();
    await press.up();
    await tester.pumpAndSettle();
    expect(chosen, [_screenshots]);
  });

  testWidgets('a press slid down out of the switcher and lifted past the '
      'albums closes the list and switches nothing', (tester) async {
    await pump(tester);
    final anchor = tester.getRect(switcher);
    final press = await tester.startGesture(anchor.center);
    await press.moveTo(anchor.bottomCenter + const Offset(0, 4));
    await tester.pumpAndSettle();
    expect(row(_screenshots), findsOneWidget);

    await press.moveTo(tester.getCenter(row(_screenshots)));
    await tester.pump();
    await press.moveTo(const Offset(5, 795));
    await tester.pump();
    await press.up();
    await tester.pumpAndSettle();
    expect(chosen, isEmpty);
    expect(row(_screenshots), findsNothing);
  });
}
