/// A grid whose host says how large each cell is drawn.
///
/// **Seam:** [PanelCatalogViewport.leafScale], observed through what the grid
/// asks a recording canvas to draw and what the host is asked.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_catalog/panel_catalog.dart';
import 'package:panel_catalog/src/viewport/render_panel_catalog.dart';
import 'package:panel_catalog/testing.dart';

import 'support/asset_scopes.dart';
import 'support/recording_canvas.dart';

final class _Rows extends ChangeNotifier implements CatalogLeafScale {
  final asked = <Rect>[];
  double first = 0.5;

  void changed() => notifyListeners();

  // The first row as said, the others not there yet.
  @override
  double scaleAt(Rect cell) {
    asked.add(cell);
    return cell.top < 60 ? first : 0;
  }
}

void main() {
  testWidgets('each cell is drawn as large as the host says, by where it is; '
      'one at 0 is not drawn; it paints again when told', (tester) async {
    final rows = _Rows();
    final snapshots = FakeCatalogSnapshotSource(
      sections: [
        CatalogSection(
          id: 'a',
          title: 'Title',
          leaves: [
            for (var i = 0; i < 8; i++)
              CatalogLeaf.unicode(String.fromCharCode(0x1F600 + i)),
          ],
        ),
      ],
    );
    final controller = PanelCatalogController();
    addTearDown(rows.dispose);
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
                leafScale: rows,
              ),
            ),
          ),
        ),
      ),
    );
    final grid = tester.renderObject<RenderPanelCatalog>(
      find.byType(PanelCatalogViewport),
    );
    var scales = const <double>[];
    int paragraphs() {
      final canvas = RecordingCanvas();
      grid.paint(TestRecordingPaintingContext(canvas), Offset.zero);
      scales = canvas.scaleCalls;
      return canvas.paragraphs;
    }

    rows.asked.clear();
    expect(paragraphs(), 1 + 4, reason: 'the title and the first row');
    expect(scales, everyElement(0.5));
    expect(rows.asked, hasLength(8));
    expect(rows.asked.first, const Rect.fromLTWH(0, 24, 80, 40));
    expect(rows.asked.last, const Rect.fromLTWH(240, 64, 80, 40));

    expect(grid.debugNeedsPaint, isFalse);
    rows
      ..first = 0
      ..changed();
    expect(grid.debugNeedsPaint, isTrue);
    await tester.pump();
    expect(paragraphs(), 1);
  });
}
