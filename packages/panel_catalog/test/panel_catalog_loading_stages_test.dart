/// How a cell rises through the loading stages before its content: an
/// outline preview drawn in the media loading style's fill and sweep, a
/// thumbnail that fades in over the preview it replaces, and which kinds of
/// leaf show a raster preview at all.
///
/// **Seam:** [PanelCatalogViewport] under a [MediaLoadingStyleScope], over a
/// real [ContentAssetScope] and a [FakeAssetProducer] the test plays by hand;
/// what is observed is what the viewport paints into the fake paintables.
library;

import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:panel_catalog/panel_catalog.dart';
import 'package:panel_catalog/src/viewport/render_panel_catalog.dart';
import 'package:panel_catalog/testing.dart';

import 'support/recording_canvas.dart';

const _theme = PanelCatalogThemeData.light;
const _outlineFill = Color(0x33123456);
const _stageFade = Duration(milliseconds: 200);

CatalogLeaf _sticker(int i) => CatalogLeaf.document(
  'sticker-$i',
  semanticKind: SemanticKind.sticker,
  mediaForm: MediaForm.still,
);

CatalogLeaf _leaf(SemanticKind kind) => CatalogLeaf.document(
  '${kind.value}-0',
  semanticKind: kind,
  mediaForm: kind == SemanticKind.gif ? MediaForm.video : MediaForm.still,
);

void main() {
  late FakeCatalogSnapshotSource snapshots;
  late PanelCatalogController controller;
  late FakeAssetProducer producer;
  late PlaybackClock clock;
  late ContentAssetScope scope;

  setUp(() {
    snapshots = FakeCatalogSnapshotSource();
    controller = PanelCatalogController();
    producer = FakeAssetProducer();
    clock = PlaybackClock(ticks: ManualPlaybackTickSource());
    scope = ContentAssetScope.withMedia(producer: producer, clock: clock);
  });
  tearDown(() {
    snapshots.dispose();
    controller.dispose();
    scope.dispose();
    clock.dispose();
  });

  Future<void> pump(
    WidgetTester tester, {
    OutlineShimmer? shimmer,
    CatalogLeaf? leaf,
    Set<SemanticKind> rasterPreviewKinds =
        ContentAssetPresets.panelRasterPreviews,
  }) {
    snapshots.replaceSections([
      CatalogSection(id: 'a', title: 'A', leaves: [leaf ?? _sticker(0)]),
    ]);
    return tester.pumpWidget(
      MaterialApp(
        home: MediaLoadingStyleScope(
          style: (platform) => platform.copyWith(
            stages: platform.stages.copyWith(
              outlineFill: _outlineFill,
              stageFade: _stageFade,
              outlineShimmer: shimmer,
              clearOutlineShimmer: shimmer == null,
            ),
          ),
          child: PanelCatalogTheme(
            data: _theme,
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 320,
                  height: 480,
                  child: PanelCatalogViewport(
                    snapshots: snapshots,
                    assets: scope,
                    controller: controller,
                    spanCount: 4,
                    cellExtent: 40,
                    headerExtent: 24,
                    rasterPreviewKinds: rasterPreviewKinds,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  RenderPanelCatalog render(WidgetTester tester) =>
      tester.renderObject(find.byType(PanelCatalogViewport));

  void paintOnce(WidgetTester tester) => render(
    tester,
  ).paint(TestRecordingPaintingContext(RecordingCanvas()), Offset.zero);

  void describeOutline(FakeAssetAttempt attempt) => attempt.describe(
    MediaDescriptor(
      key: attempt.request.key,
      kind: MediaKind.still,
      preview: const MediaPreview.outline('M0 0h1v1z', MediaDimensions(1, 1)),
    ),
  );

  group('an outline preview', () {
    testWidgets('is drawn in the style\'s outline fill', (tester) async {
      await pump(tester);
      describeOutline(producer.last);
      final preview = producer.last.advance(AssetStage.preview);
      await tester.pump();

      paintOnce(tester);

      expect(
        preview.paints.last.context.outline,
        const OutlineLook(fill: _outlineFill),
      );
    });

    testWidgets('carries the shimmer\'s highlight while playback runs', (
      tester,
    ) async {
      await pump(
        tester,
        shimmer: const OutlineShimmer(sweep: Duration(milliseconds: 1000)),
      );
      describeOutline(producer.last);
      final preview = producer.last.advance(AssetStage.preview);
      await tester.pump();
      render(tester).debugFrameTime = () => const Duration(milliseconds: 250);

      paintOnce(tester);

      expect(preview.paints.last.context.outline?.fill, _outlineFill);
      expect(
        preview.paints.last.context.outline?.highlight,
        closeTo(0.25, 1e-6),
      );
    });

    testWidgets('sweeps across the screen, so the cells draw one band', (
      tester,
    ) async {
      await pump(
        tester,
        shimmer: const OutlineShimmer(sweep: Duration(milliseconds: 1000)),
      );
      describeOutline(producer.last);
      final preview = producer.last.advance(AssetStage.preview);
      await tester.pump();

      paintOnce(tester);

      // The 320 x 480 viewport sits centred on an 800 x 600 screen and is
      // painted at the origin: the screen is up and to the left of it.
      expect(
        preview.paints.last.context.outline?.sweep,
        const Rect.fromLTWH(-240, -60, 800, 600),
      );
    });

    testWidgets('rests flat while playback is paused', (tester) async {
      await pump(
        tester,
        shimmer: const OutlineShimmer(sweep: Duration(milliseconds: 1000)),
      );
      describeOutline(producer.last);
      final preview = producer.last.advance(AssetStage.preview);
      scope.clock.setPaused(PlaybackPauseLayer.lowPower, paused: true);
      await tester.pump();
      render(tester).debugFrameTime = () => const Duration(milliseconds: 250);

      paintOnce(tester);

      expect(
        preview.paints.last.context.outline,
        const OutlineLook(fill: _outlineFill),
      );
    });
  });

  group('a thumbnail over the preview', () {
    testWidgets('fades in over the style\'s stage fade, the preview under it', (
      tester,
    ) async {
      // A host that shows a sticker's raster preview.
      await pump(tester, rasterPreviewKinds: {SemanticKind.sticker});
      var now = const Duration(seconds: 10);
      render(tester).debugFrameTime = () => now;
      final preview = producer.last.advance(AssetStage.preview);
      await tester.pump();
      paintOnce(tester);
      final thumb = producer.last.advance(AssetStage.placeholder);
      await tester.pump();

      paintOnce(tester);
      expect(thumb.paints.last.context.opacity, 0);
      now += _stageFade ~/ 2;
      final under = preview.paints.length;
      paintOnce(tester);
      expect(thumb.paints.last.context.opacity, closeTo(0.5, 1e-6));
      expect(preview.paints, hasLength(under + 1));

      now += _stageFade;
      paintOnce(tester);
      expect(thumb.paints.last.context.opacity, 1);
    });

    testWidgets('a thumbnail with no preview before it shows at once', (
      tester,
    ) async {
      await pump(tester);
      render(tester).debugFrameTime = () => const Duration(seconds: 10);
      final thumb = producer.last.advance(AssetStage.placeholder);
      await tester.pump();

      paintOnce(tester);

      expect(thumb.paints.last.context.opacity, 1);
    });
  });

  // Each kind of leaf as the panel shows it by default, from attach to its
  // content: whether its raster preview (a descriptor's or a derived one)
  // is drawn while it loads, and whether the content then fades in over it.
  group('the raster preview per kind of leaf', () {
    const table = <(SemanticKind, {bool raster})>[
      (SemanticKind.sticker, raster: false),
      (SemanticKind.customEmoji, raster: false),
      (SemanticKind.mask, raster: false),
      (SemanticKind.gif, raster: true),
    ];
    for (final (kind, :raster) in table) {
      testWidgets('a ${kind.value} ${raster ? 'shows' : 'never shows'} it, '
          'during the load and under its content\'s fade', (tester) async {
        await pump(tester, leaf: _leaf(kind));
        var now = const Duration(seconds: 10);
        render(tester).debugFrameTime = () => now;
        final preview = producer.last.advance(AssetStage.preview);
        await tester.pump();
        paintOnce(tester);
        expect(preview.paints, raster ? isNotEmpty : isEmpty);

        final content = producer.last.advance(AssetStage.full);
        await tester.pump();
        final before = preview.paints.length;
        paintOnce(tester);
        expect(content.paints.last.context.opacity, lessThan(1));
        expect(
          preview.paints.length,
          raster ? before + 1 : 0,
          reason: 'the stand-in under the fading content',
        );

        now += const Duration(seconds: 1);
        paintOnce(tester);
        expect(content.paints.last.context.opacity, 1);
        if (!raster) expect(preview.paints, isEmpty);
      });
    }

    testWidgets('a sticker\'s outline preview is drawn all the same', (
      tester,
    ) async {
      await pump(tester);
      describeOutline(producer.last);
      final preview = producer.last.advance(AssetStage.preview);
      await tester.pump();

      paintOnce(tester);

      expect(preview.paints, isNotEmpty);
    });
  });
}
