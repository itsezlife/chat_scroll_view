import 'dart:ui';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/src/icons/lucide/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('stock registry', () {
    const registry = ChromeIconRegistry.stock;

    test('every stock id resolves to a registered painter', () {
      for (final id in ChromeIconId.stockIds) {
        expect(registry.contains(id), isTrue, reason: id.value);
        expect(registry.painterFor(id), isNot(ChromeIconRegistry.fallback));
      }
    });

    test('stock ids are distinct', () {
      final values = ChromeIconId.stockIds.map((id) => id.value).toList();
      expect(values.toSet(), hasLength(values.length));
    });

    test('the stock icons are font glyphs, so any two can morph', () {
      final glyphs = [
        for (final id in ChromeIconId.stockIds)
          if (!ChromeIconId.markIds.contains(id) &&
              !ChromeIconId.strokeIds.contains(id))
            switch (registry.painterFor(id)) {
              ChromeIconPainter$Font(:final icon, turn: 0, scale: 1) => icon,
              _ => fail('${id.value} is not an upright, unscaled font glyph'),
            },
      ];
      // One glyph per id, but for the sent mark, which is the confirm's
      // check by meaning.
      expect(glyphs.toSet(), hasLength(glyphs.length - 1));
      expect(
        registry.painterFor(ChromeIconId.sent),
        registry.painterFor(ChromeIconId.confirm),
      );
      expect(glyphs.map((g) => (g.fontFamily, g.fontPackage)).toSet(), {
        ('Lucide', 'chrome_foundation'),
      });
    });
  });

  test('the media and paging ids paint their Lucide glyphs', () {
    final expected = {
      ChromeIconId.camera: LucideIcons.camera,
      ChromeIconId.video: LucideIcons.film,
      ChromeIconId.audio: LucideIcons.music,
      ChromeIconId.file: LucideIcons.file,
      ChromeIconId.spoiler: LucideIcons.sparkles,
      ChromeIconId.next: LucideIcons.chevronRight,
      ChromeIconId.previous: LucideIcons.chevronLeft,
      ChromeIconId.preview: LucideIcons.eye,
      ChromeIconId.openExternal: LucideIcons.externalLink,
      ChromeIconId.ungroup: LucideIcons.ungroup,
      ChromeIconId.highQuality: LucideIcons.imageUp,
    };
    for (final MapEntry(key: id, value: icon) in expected.entries) {
      expect(ChromeIconId.stockIds, contains(id), reason: id.value);
      expect(
        ChromeIconRegistry.stock.painterFor(id),
        ChromeIconPainter.font(icon),
        reason: id.value,
      );
    }
  });

  test('the outlined heart is one closed line', () {
    final painter = ChromeIconRegistry.stock.painterFor(
      ChromeIconId.nextReaction,
    );
    final lines = (painter as ChromeIconPainter$Stroke).glyph.path
        .computeMetrics()
        .toList();
    expect(lines.single.isClosed, isTrue);
  });

  test('a camera has a glyph for changing it and its flash, on and off', () {
    expect(
      ChromeIconId.strokeIds,
      containsAll(<ChromeIconId>[
        ChromeIconId.switchCamera,
        ChromeIconId.flash,
        ChromeIconId.flashOff,
      ]),
    );
  });

  test('a thing opened once has a one in a broken ring', () {
    expect(ChromeIconId.strokeIds, contains(ChromeIconId.viewOnce));
    expect(ChromeIconId.stockIds, contains(ChromeIconId.viewOnce));
  });

  test('a thing that burns down as it plays has a flame', () {
    expect(ChromeIconId.strokeIds, contains(ChromeIconId.flame));
    expect(ChromeIconId.stockIds, contains(ChromeIconId.flame));
    expect(ChromeIconRegistry.stock.contains(ChromeIconId.flame), isTrue);
  });

  test('adding something is a plus', () {
    expect(ChromeIconId.stockIds.map((id) => id.value), contains('add'));
  });

  test('a language is a globe', () {
    expect(ChromeIconId.strokeIds, contains(ChromeIconId.language));
  });

  test('a player has glyphs for its neighbours, order, repeat and volume', () {
    expect(
      ChromeIconId.strokeIds,
      containsAll(<ChromeIconId>[
        ChromeIconId.skipPrevious,
        ChromeIconId.skipNext,
        ChromeIconId.repeat,
        ChromeIconId.repeatOne,
        ChromeIconId.shuffle,
        ChromeIconId.reversed,
        ChromeIconId.volumeLow,
        ChromeIconId.volumeHigh,
        ChromeIconId.cast,
      ]),
    );
  });

  test('a control\'s stroke is one path within its box', () {
    for (final id in ChromeIconId.strokeIds) {
      switch (ChromeIconRegistry.stock.painterFor(id)) {
        case ChromeIconPainter$Stroke(:final glyph, :final weight):
          final drawn = glyph.path.getBounds().inflate(weight / 2);
          expect(drawn.left, greaterThan(0), reason: id.value);
          expect(drawn.top, greaterThan(0), reason: id.value);
          expect(drawn.right, lessThan(glyph.grid), reason: id.value);
          expect(drawn.bottom, lessThan(glyph.grid), reason: id.value);
        case _:
          fail('${id.value} is not a stroke');
      }
    }
  });

  group('filled marks', () {
    test('the marks paint one filled path each, within their box', () {
      for (final id in ChromeIconId.markIds) {
        final painter = ChromeIconRegistry.stock.painterFor(id);
        if (painter case ChromeIconPainter$Paint(:final paint)) {
          final recorder = PictureRecorder();
          final canvas = _CountingCanvas(Canvas(recorder));
          paint(canvas, const Size.square(14), const Color(0xFF000000));
          recorder.endRecording().dispose();
          expect(canvas.paths, hasLength(1), reason: id.value);
          final bounds = canvas.paths.single;
          expect(
            const Rect.fromLTWH(
                  0,
                  0,
                  14,
                  14,
                ).inflate(0.01).contains(bounds.topLeft) &&
                const Rect.fromLTWH(
                  0,
                  0,
                  14,
                  14,
                ).inflate(0.01).contains(bounds.bottomRight),
            isTrue,
            reason: '${id.value} at $bounds',
          );
        } else {
          fail('${id.value} is not a painted mark');
        }
      }
    });
  });

  group('lookup', () {
    test('an unknown id resolves to the neutral fallback glyph', () {
      const registry = ChromeIconRegistry.stock;
      const unknown = ChromeIconId('no-such-icon');
      expect(registry.contains(unknown), isFalse);
      expect(registry.painterFor(unknown), same(ChromeIconRegistry.fallback));
      expect(ChromeIconRegistry.fallback, isA<ChromeIconPainter$Font>());
    });
  });

  group('registration', () {
    const custom = ChromeIconId('host-star');
    const star = ChromeIconPainter.font(Icons.star_rounded);

    test('withPainters() adds a painter for a custom id', () {
      final registry = ChromeIconRegistry.stock.withPainters({custom: star});
      expect(registry.contains(custom), isTrue);
      expect(registry.painterFor(custom), same(star));
    });

    test('withPainters() leaves the original registry untouched', () {
      ChromeIconRegistry.stock.withPainters({custom: star});
      expect(ChromeIconRegistry.stock.contains(custom), isFalse);
    });

    test('a host painter replaces a stock id', () {
      final registry = ChromeIconRegistry.stock.withPainters({
        ChromeIconId.send: star,
      });
      expect(registry.painterFor(ChromeIconId.send), same(star));
      expect(
        registry.painterFor(ChromeIconId.emoji),
        ChromeIconRegistry.stock.painterFor(ChromeIconId.emoji),
      );
    });

    test('registries with the same entries are equal', () {
      expect(
        ChromeIconRegistry.stock.withPainters({custom: star}),
        ChromeIconRegistry.stock.withPainters({custom: star}),
      );
      expect(
        ChromeIconRegistry.stock.withPainters({custom: star}),
        isNot(ChromeIconRegistry.stock),
      );
    });
  });

  group('ChromeIconId', () {
    test('compares by value', () {
      expect(const ChromeIconId('a') == const ChromeIconId('a'), isTrue);
      expect(const ChromeIconId('a') == const ChromeIconId('b'), isFalse);
    });

    test('rejects an empty id', () {
      expect(() => ChromeIconId(''), throwsAssertionError);
    });
  });
}

// Records each drawn path's bounds in canvas units, after the transform.
final class _CountingCanvas implements Canvas {
  _CountingCanvas(this._inner);

  final Canvas _inner;
  final List<Rect> paths = [];
  Matrix4 _transform = Matrix4.identity();
  final List<Matrix4> _saved = [];

  @override
  void save() {
    _saved.add(_transform.clone());
    _inner.save();
  }

  @override
  void restore() {
    _transform = _saved.removeLast();
    _inner.restore();
  }

  @override
  void translate(double dx, double dy) {
    _transform = _transform.clone()..translateByDouble(dx, dy, 0, 1);
    _inner.translate(dx, dy);
  }

  @override
  void scale(double sx, [double? sy]) {
    _transform = _transform.clone()..scaleByDouble(sx, sy ?? sx, 1, 1);
    _inner.scale(sx, sy);
  }

  @override
  void drawPath(Path path, Paint paint) {
    expect(paint.style, PaintingStyle.fill);
    paths.add(MatrixUtils.transformRect(_transform, path.getBounds()));
    _inner.drawPath(path, paint);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      fail('a mark draws only paths: ${invocation.memberName}');
}
