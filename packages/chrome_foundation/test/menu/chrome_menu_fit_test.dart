/// Where a chrome menu stands against its anchor, read as plain Dart.
///
/// **Seam:** `ChromeMenuFit.place`, a pure function of the anchor, the
/// menu's size, the room on screen and the placement.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _bounds = Rect.fromLTRB(8, 24, 392, 792);
const _size = Size(200, 150);

void main() {
  group('ChromeMenuFit.place', () {
    test('a drop-down hangs below its anchor, end edges aligned', () {
      final frame = ChromeMenuFit.place(
        anchor: const Rect.fromLTWH(340, 40, 48, 48),
        size: _size,
        bounds: _bounds,
        placement: const ChromeMenuPlacement(offset: 4),
      );
      expect(frame.side, ChromeMenuSide.below);
      expect(frame.rect, const Rect.fromLTWH(188, 92, 200, 150));
    });

    test('a covering menu takes the anchor\'s top, risen by the offset', () {
      final frame = ChromeMenuFit.place(
        anchor: const Rect.fromLTWH(340, 40, 48, 48),
        size: _size,
        bounds: _bounds,
        placement: const ChromeMenuPlacement(covers: true, offset: 8),
      );
      expect(frame.rect.top, 32);
      expect(frame.rect.right, 388);
    });

    test('stands inside the edge it lines up with, by the inset', () {
      Rect at(ChromeMenuAlign align, {TextDirection? direction}) =>
          ChromeMenuFit.place(
            anchor: const Rect.fromLTWH(100, 40, 240, 48),
            size: _size,
            bounds: _bounds,
            textDirection: direction ?? TextDirection.ltr,
            placement: ChromeMenuPlacement(align: align, inset: 4),
          ).rect;
      expect(at(ChromeMenuAlign.start).left, 104);
      expect(at(ChromeMenuAlign.end).right, 336);
      expect(at(ChromeMenuAlign.end, direction: TextDirection.rtl).left, 104);
      expect(at(ChromeMenuAlign.center).center.dx, 220);
    });

    test('flips above when it does not fit below but fits above', () {
      final frame = ChromeMenuFit.place(
        anchor: const Rect.fromLTWH(20, 700, 48, 48),
        size: _size,
        bounds: _bounds,
        placement: const ChromeMenuPlacement(align: ChromeMenuAlign.start),
      );
      expect(frame.side, ChromeMenuSide.above);
      expect(frame.rect, const Rect.fromLTWH(20, 550, 200, 150));
    });

    test('does not flip when told not to; the height is cut to the room', () {
      final frame = ChromeMenuFit.place(
        anchor: const Rect.fromLTWH(20, 700, 48, 48),
        size: _size,
        bounds: _bounds,
        placement: const ChromeMenuPlacement(
          align: ChromeMenuAlign.start,
          flips: false,
        ),
      );
      expect(frame.side, ChromeMenuSide.below);
      expect(frame.rect.top, 748);
      expect(frame.rect.height, 792 - 748);
    });

    test('standing on the anchor, centred, slides inside the bounds', () {
      final frame = ChromeMenuFit.place(
        anchor: const Rect.fromLTWH(360, 700, 32, 32),
        size: _size,
        bounds: _bounds,
        placement: const ChromeMenuPlacement(
          side: ChromeMenuSide.above,
          covers: true,
          align: ChromeMenuAlign.center,
        ),
      );
      expect(frame.rect.bottom, 732);
      expect(frame.rect.right, 392);
    });

    test('end is the left edge in right-to-left text', () {
      final frame = ChromeMenuFit.place(
        anchor: const Rect.fromLTWH(12, 40, 48, 48),
        size: _size,
        bounds: _bounds,
        placement: const ChromeMenuPlacement(),
        textDirection: TextDirection.rtl,
      );
      expect(frame.rect.left, 12);
    });

    test('a menu wider than the bounds takes their width', () {
      final frame = ChromeMenuFit.place(
        anchor: const Rect.fromLTWH(340, 40, 48, 48),
        size: const Size(500, 100),
        bounds: _bounds,
        placement: const ChromeMenuPlacement(),
      );
      expect(frame.rect.left, 8);
      expect(frame.rect.width, 384);
    });

    test('on the roomier side when it fits on neither', () {
      final frame = ChromeMenuFit.place(
        anchor: const Rect.fromLTWH(20, 300, 48, 48),
        size: const Size(200, 600),
        bounds: _bounds,
        placement: const ChromeMenuPlacement(align: ChromeMenuAlign.start),
      );
      expect(frame.side, ChromeMenuSide.below);
      expect(frame.rect.top, 348);
      expect(frame.rect.bottom, 792);
    });
  });
}
