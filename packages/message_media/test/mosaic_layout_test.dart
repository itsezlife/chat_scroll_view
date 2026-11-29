import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

void main() {
  group('MosaicLayout.project', () {
    test('2× qq projects equal side-by-side cells with gap', () {
      final grouped = GroupedMessages.calculate(
        members: const [
          GroupedMediaMember(id: MediaItemId('m1'), aspectRatio: 1),
          GroupedMediaMember(id: MediaItemId('m2'), aspectRatio: 1),
        ],
      );
      final mosaic = MosaicLayout.project(
        positions: grouped.positions,
        mosaicWidth: 400,
      );
      expect(mosaic.cells, hasLength(2));
      expect(mosaic.size.width, 400);
      final a = mosaic.cells[0].rect;
      final b = mosaic.cells[1].rect;
      expect(a.width + b.width + MediaLayoutMetrics.cellGap, closeTo(400, 0.5));
      expect(b.left - a.right, closeTo(MediaLayoutMetrics.cellGap, 0.01));
    });

    test('2× ww stacked cells share full width', () {
      final grouped = GroupedMessages.calculate(
        members: const [
          GroupedMediaMember(id: MediaItemId('m3'), aspectRatio: 2),
          GroupedMediaMember(id: MediaItemId('m4'), aspectRatio: 2),
        ],
      );
      final mosaic = MosaicLayout.project(
        positions: grouped.positions,
        mosaicWidth: 400,
      );
      expect(mosaic.cells[0].rect.width, 400);
      expect(mosaic.cells[1].rect.width, 400);
      expect(
        mosaic.cells[1].rect.top - mosaic.cells[0].rect.bottom,
        closeTo(MediaLayoutMetrics.cellGap, 0.01),
      );
    });

    test('3× first narrow — left and bottom-right bottoms align', () {
      // siblingHeights is [bottom, top] (sum-only); row bands must come from
      // the right-column peers or the tall left cell undershoots / right hangs.
      final grouped = GroupedMessages.calculate(
        members: const [
          GroupedMediaMember(id: MediaItemId('m5'), aspectRatio: 0.5),
          GroupedMediaMember(id: MediaItemId('m6'), aspectRatio: 1),
          GroupedMediaMember(id: MediaItemId('m7'), aspectRatio: 1),
        ],
      );
      expect(grouped.hasSibling, isTrue);
      final mosaic = MosaicLayout.project(
        positions: grouped.positions,
        mosaicWidth: 300,
      );
      final left = mosaic.cells[0].rect;
      final topRight = mosaic.cells[1].rect;
      final bottomRight = mosaic.cells[2].rect;
      expect(left.bottom, closeTo(bottomRight.bottom, 0.01));
      expect(left.top, closeTo(topRight.top, 0.01));
      expect(
        bottomRight.top - topRight.bottom,
        closeTo(MediaLayoutMetrics.cellGap, 0.01),
      );
    });

    // A narrow first cell beside a stack: every cell sits in the block, none
    // overlaps another, and together they cover it (seams aside), on either
    // side of the chat. The stack's lower cells span the full line, so they
    // are placed right of the tall cell on both sides.
    for (final isOut in [false, true]) {
      for (final (name, aspects) in [
        ('3, the stack filling the line', [0.5625, 0.4615, 1.7778]),
        ('3, the stack narrower than the line', [0.4615, 0.4615, 0.4615]),
        ('4, the stack narrower than the line', [0.4615, 0.6, 0.6, 0.6]),
      ]) {
        test('${isOut ? 'outgoing' : 'incoming'} first narrow of $name: the '
            'cells tile the block', () {
          final grouped = GroupedMessages.calculate(
            members: [
              for (final (i, aspect) in aspects.indexed)
                GroupedMediaMember(id: MediaItemId('n$i'), aspectRatio: aspect),
            ],
            isOut: isOut,
          );
          expect(grouped.hasSibling, isTrue);
          final mosaic = MosaicLayout.project(
            positions: grouped.positions,
            mosaicWidth: 300,
          );
          final block = Offset.zero & mosaic.size;
          final rects = [for (final cell in mosaic.cells) cell.rect];
          var area = 0.0;
          for (final (i, rect) in rects.indexed) {
            expect(block.expandToInclude(rect), block, reason: 'cell $i');
            for (final other in rects.skip(i + 1)) {
              expect(rect.intersect(other).isEmpty, isTrue, reason: '$i');
            }
            area += rect.width * rect.height;
          }
          final union = rects.reduce((a, b) => a.expandToInclude(b));
          expect(union, block);
          // Only the seams are left uncovered.
          expect(area / (block.width * block.height), greaterThan(0.98));
        });
      }
    }
  });
}
