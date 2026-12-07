import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

/// Pixel checks for stroke glyphs: render a glyph, render its ideal shape,
/// and count the pixels where the glyph covers more than the ideal does.
///
/// A glyph whose strokes meet at a corner as separate segments shows a bump
/// there: caps that stick out past the round join, and antialiased edges
/// that composite twice. Neither shows in a widget test's finders; both show
/// as pixels the ideal shape (the same polyline stroked as one path with a
/// round join) does not cover. The check runs at several device pixel
/// ratios, because a quarter-unit bump is under the antialiasing at 1x and
/// plain at 3x.
///
/// Rendering is asynchronous: in a widget test, call these inside
/// `tester.runAsync`.
abstract final class StrokeGlyphPixels {
  /// The coverage (alpha, one byte a pixel) of [paint] drawn into a
  /// [size]-logical canvas at [pixelRatio], in opaque black on transparent.
  static Future<Uint8List> coverage(
    void Function(Canvas canvas, Size size) paint,
    Size size, {
    double pixelRatio = 1,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(pixelRatio);
    paint(canvas, size);
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (size.width * pixelRatio).round(),
      (size.height * pixelRatio).round(),
    );
    picture.dispose();
    try {
      return await coverageOfImage(image);
    } finally {
      image.dispose();
    }
  }

  /// The coverage of [image]: its alpha channel, one byte a pixel.
  static Future<Uint8List> coverageOfImage(ui.Image image) async {
    final bytes = (await image.toByteData())!.buffer.asUint8List();
    return Uint8List.fromList([
      for (var i = 3; i < bytes.length; i += 4) bytes[i],
    ]);
  }

  /// How many pixels [actual] covers more than [ideal] does by over
  /// [tolerance] (of 255): the glyph's protrusion past its ideal shape.
  ///
  /// The default tolerance passes the antialiasing noise between two
  /// renderings of one shape and fails a quarter of a pixel's bump.
  static int protrusion(
    Uint8List actual,
    Uint8List ideal, {
    int tolerance = 48,
  }) {
    assert(actual.length == ideal.length, 'compare images of one size');
    var count = 0;
    for (var i = 0; i < actual.length; i++) {
      if (actual[i] - ideal[i] > tolerance) count++;
    }
    return count;
  }
}
