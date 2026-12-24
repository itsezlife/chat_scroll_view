/// The mark a leaf carries: the chosen one's box, the locked one's lock over
/// its content, and the one whose picture is elsewhere.
///
/// **Seam:** [PanelCatalogViewport] over leaves with marks, observed through
/// what it asks a recording canvas to draw, its semantics and its taps.
library;

import 'package:content_model/content_model.dart' show ContentKey;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_catalog/panel_catalog.dart';
import 'package:panel_catalog/src/viewport/render_panel_catalog.dart';
import 'package:panel_catalog/testing.dart';

import 'support/asset_scopes.dart';
import 'support/recording_canvas.dart';
import 'support/semantics_support.dart';

void main() {
  late FakeCatalogSnapshotSource snapshots;
  late PanelCatalogController controller;
  late List<int> taps;

  CatalogSection section(List<CatalogLeafMark> marks) => CatalogSection(
    id: 'a',
    title: 'Title',
    leaves: [
      for (final (i, mark) in marks.indexed)
        CatalogLeaf.unicode(String.fromCharCode(0x1F600 + i), mark: mark),
    ],
  );

  Future<RecordingCanvas> paintOf(
    WidgetTester tester,
    List<CatalogLeafMark> marks,
  ) async {
    snapshots = FakeCatalogSnapshotSource(sections: [section(marks)]);
    controller = PanelCatalogController();
    taps = [];
    addTearDown(snapshots.dispose);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PanelCatalogTheme(
          data: PanelCatalogThemeData.light,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 320,
              height: 480,
              child: PanelCatalogViewport(
                snapshots: snapshots,
                assets: textGlyphScope(),
                controller: controller,
                spanCount: 4,
                cellExtent: 40,
                headerExtent: 24,
                onLeafTap: (hit) => taps.add(hit.index),
              ),
            ),
          ),
        ),
      ),
    );
    final canvas = RecordingCanvas();
    tester
        .renderObject<RenderPanelCatalog>(find.byType(PanelCatalogViewport))
        .paint(TestRecordingPaintingContext(canvas), Offset.zero);
    return canvas;
  }

  testWidgets('a cell for the rest of a fold is a pill that says how many', (
    tester,
  ) async {
    await paintOf(tester, const [CatalogLeafMark.none]);
    snapshots.replaceSections([
      const CatalogSection(
        id: 'a',
        title: 'Title',
        leaves: [
          CatalogLeaf.more(12, key: ContentKey.document('hidden')),
        ],
      ),
    ]);
    await tester.pump();
    final canvas = RecordingCanvas();
    tester
        .renderObject<RenderPanelCatalog>(find.byType(PanelCatalogViewport))
        .paint(TestRecordingPaintingContext(canvas), Offset.zero);
    // The title and the count.
    expect(canvas.paragraphs, 2);
    expect(canvas.rrects.single.rrect.blRadiusX, 11);
  });

  testWidgets('a chosen cell has a box 1 inside it, of radius 4', (
    tester,
  ) async {
    final plain = await paintOf(tester, const [CatalogLeafMark.none]);
    expect(plain.rrects, isEmpty);

    final canvas = await paintOf(tester, const [
      CatalogLeafMark.none,
      CatalogLeafMark.chosen,
    ]);
    expect(
      canvas.rrects.single.rrect,
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(81, 25, 78, 38),
        const Radius.circular(4),
      ),
    );
  });

  testWidgets('a locked cell has a lock in its bottom end corner, and is '
      'pressed as any other', (tester) async {
    final canvas = await paintOf(tester, const [CatalogLeafMark.locked]);
    final disc = canvas.circles.single;
    expect(disc.radius, closeTo(8.33, 0.001));
    expect(disc.center.dx, closeTo(80 - 8.33, 0.001));
    expect(disc.center.dy, closeTo(64 - 8.33, 0.001));

    await tester.tapAt(const Offset(40, 44));
    await tester.pump(const Duration(milliseconds: 200));
    expect(taps, [0]);
  });

  testWidgets('a chosen cell is told to be selected', (tester) async {
    final semantics = tester.ensureSemantics();
    await paintOf(tester, const [CatalogLeafMark.none, CatalogLeafMark.chosen]);
    expect(
      viewportNodeLabelled(tester, '\u{1F601}'),
      isSemantics(isButton: true, isSelected: true),
    );
    semantics.dispose();
  });

  test('the mark is part of what a leaf is', () {
    expect(
      CatalogLeaf.unicode('a', mark: CatalogLeafMark.away),
      isNot(CatalogLeaf.unicode('a')),
    );
  });
}
