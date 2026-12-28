/// The header floating over the iOS Gallery: the close button, the album's
/// name, the count of the selection and the menu; the content fading out
/// under it; the selected-items preview behind its count.
///
/// **Seam:** the sheet with the Gallery page over a fake library, on the iOS
/// policy.
library;

import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_ui/mpx_ui.dart';

import '../gallery/gallery_rig.dart';

const _ios = AttachSheetPolicy.ios();

void main() {
  Future<GalleryRig> open(
    WidgetTester tester, {
    LibraryAccess access = LibraryAccess.full,
  }) async {
    final library = FakeMediaLibrary(assets: 300, access: access)
      ..addAlbum(
        const LibraryAlbumId('trip'),
        title: 'Trip',
        assets: [for (var i = 0; i < 40; i++) FakeMediaLibrary.assetAt(i).id],
      );
    final rig = GalleryRig(tester, library: library, policy: _ios);
    await rig.open();
    return rig;
  }

  final header = GalleryRig.key('attach-floating-header');
  final lead = GalleryRig.key('attach-floating-lead');
  final count = GalleryRig.key('attach-floating-count-tap');
  final more = GalleryRig.key('attach-overflow');
  final preview = GalleryRig.key('attach-gallery-preview');
  final switcher = find.byType(LibraryAlbumSwitcher);

  double edge(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(GalleryRig.key('attach-floating-edge'))
      .opacity;

  Color titleColor(WidgetTester tester) => tester
      .widget<Text>(
        find.descendant(of: switcher, matching: find.byType(Text)).first,
      )
      .style!
      .color!;

  Future<void> pick(GalleryRig rig, int index) async {
    await rig.tester.tapAt(
      rig.tester.getTopRight(GalleryRig.cell(index)) + const Offset(-12, 12),
    );
    await rig.run();
  }

  testWidgets('nothing selected: the close button 16 in and 16 down, the '
      "album's name in the middle, the grid from 68; no count, no menu", (
    tester,
  ) async {
    final rig = await open(tester);
    final sheet = tester.getRect(header);
    final close = tester.getRect(lead);
    // The sheet at rest is drawn a little smaller, floating off the sides.
    final scale = sheet.width / tester.getSize(header).width;
    expect(tester.getSize(lead), const Size.square(44));
    expect((close.left - sheet.left) / scale, closeTo(16, 0.1));
    expect((close.top - sheet.top) / scale, closeTo(16, 0.1));
    expect(tester.getCenter(switcher).dx, closeTo(sheet.center.dx, 0.5));
    expect(count, findsNothing);
    expect(more, findsNothing);
    expect(edge(tester), 0);
    expect(rig.controller.isExpanded, isFalse);
    expectChromeText(tester, within: header);
  });

  testWidgets('picks bring the count and the menu, growing in as they fade; '
      'the last one gone takes them away', (tester) async {
    final rig = await open(tester);
    await tester.tapAt(
      tester.getTopRight(GalleryRig.cell(1)) + const Offset(-12, 12),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    double scale() => tester
        .widget<Transform>(
          find
              .descendant(
                of: GalleryRig.key('attach-floating-count'),
                matching: find.byType(Transform),
              )
              .first,
        )
        .transform
        .storage[0];
    expect(scale(), inExclusiveRange(0.3, 0.7));
    await rig.run();
    expect(scale(), 1);
    expect(count, findsOneWidget);
    expect(more, findsOneWidget);
    expect(tester.getSize(count).height, 44);
    expect(
      tester.getRect(count).left - tester.getRect(lead).right,
      closeTo(12, 0.5),
    );
    expect(find.bySemanticsLabel('1 photo selected'), findsOneWidget);
    await pick(rig, 1);
    expect(rig.sheet.selection.isEmpty, isTrue);
    expect(count, findsNothing);
    expect(more, findsNothing);
  });

  testWidgets('scrolled off its top the grid fades out under the header; '
      'further, the fade is a dark shade and the name light', (tester) async {
    final rig = await open(tester);
    unawaited(rig.controller.expand());
    await rig.run();
    final grid = Scrollable.of(tester.element(GalleryRig.cell(0))).position;
    final plain = titleColor(tester);
    grid.jumpTo(4);
    await rig.run();
    expect(edge(tester), 0);
    grid.jumpTo(12);
    await rig.run();
    expect(edge(tester), 1);
    expect(titleColor(tester), plain);
    grid.jumpTo(60);
    await rig.run();
    expect(edge(tester), 1);
    expect(titleColor(tester), const Color(0xFFFFFFFF));
    grid.jumpTo(0);
    await rig.run();
    expect(edge(tester), 0);
    expect(titleColor(tester), plain);
  });

  testWidgets('the count opens the preview and the button turns to back; a '
      'burst on either is one switch', (tester) async {
    final rig = await open(tester);
    await pick(rig, 1);
    await pick(rig, 2);
    await tester.tap(count);
    await tester.tap(count, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(count, warnIfMissed: false);
    await rig.run();
    expect(preview, findsOneWidget);
    expect(count, findsNothing);
    expect(find.bySemanticsLabel('Back'), findsOneWidget);

    await tester.tap(lead);
    await tester.tap(lead);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(lead);
    await rig.run();
    expect(preview, findsNothing);
    expect(rig.sheet.outcome, isNull);
    expect(find.byType(ChromeAlert), findsNothing);
    expect(rig.sheet.selection.length, 2);
  });

  testWidgets('close closes with nothing selected, and asks first with picks', (
    tester,
  ) async {
    final rig = await open(tester);
    await pick(rig, 1);
    await tester.tap(lead);
    await tester.tap(lead, warnIfMissed: false);
    await rig.run();
    expect(rig.sheet.outcome, isNull);
    final keep = ChromeStringsPresets.english.attach.cancelSelectionKeep;
    expect(find.text(keep), findsOneWidget);
    await tester.tap(find.text(keep));
    await rig.run();
    await pick(rig, 1);
    await tester.tap(lead);
    await rig.run();
    expect(rig.sheet.outcome, isA<AttachOutcome$Cancelled>());
  });

  testWidgets('another album cross-fades the name over 0.2 s', (tester) async {
    final rig = await open(tester);
    await tester.tap(switcher);
    await rig.run();
    final row = find.byKey(ChromeMenuRow.keyOf('attach-album-trip'));
    final before = tester
        .widget<Text>(
          find.descendant(of: switcher, matching: find.byType(Text)).first,
        )
        .data!;
    await tester.tap(row);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.descendant(of: header, matching: find.text(before)),
      findsOneWidget,
      reason: 'the old name on its way out',
    );
    await rig.run();
    expect(
      find.descendant(of: header, matching: find.text(before)),
      findsNothing,
    );
    expect(
      find.descendant(of: header, matching: find.text('Trip')),
      findsOneWidget,
    );
  });

  testWidgets('without access: the close button and a plain name', (
    tester,
  ) async {
    await open(tester, access: LibraryAccess.denied);
    expect(lead, findsOneWidget);
    expect(switcher, findsNothing);
    expect(GalleryRig.key('attach-gallery-title'), findsOneWidget);
    expect(count, findsNothing);
  });
}
