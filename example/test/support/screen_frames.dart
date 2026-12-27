import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the screen showed in one frame.
final class ScreenFrame {
  ScreenFrame._(this._pixels, this._width, this._height);

  /// The frame on the screen now, a pixel for each logical one.
  static Future<ScreenFrame> take(WidgetTester tester) async {
    final view = tester.binding.renderViews.single;
    // The screen is read as it was composited.
    // ignore: invalid_use_of_protected_member
    final layer = view.layer! as OffsetLayer;
    final size = view.size;
    final density = tester.view.devicePixelRatio;
    final image = layer.toImageSync(
      Offset.zero & (size * density),
      pixelRatio: 1 / density,
    );
    try {
      final data = await tester.runAsync(image.toByteData);
      return ScreenFrame._(
        data!.buffer.asUint8List(),
        image.width,
        image.height,
      );
    } finally {
      image.dispose();
    }
  }

  final Uint8List _pixels;
  final int _width;
  final int _height;

  /// The colour at [place].
  Color at(Offset place) {
    final at = (place.dy.round() * _width + place.dx.round()) * 4;
    return Color.fromARGB(
      _pixels[at + 3],
      _pixels[at],
      _pixels[at + 1],
      _pixels[at + 2],
    );
  }

  /// How much of [within] looks otherwise than in [other]: the share of its
  /// pixels one of whose colours is more than [tolerance] away.
  double changedFrom(ScreenFrame other, Rect within, {int tolerance = 24}) {
    final box = within.intersect(
      Rect.fromLTWH(0, 0, _width.toDouble(), _height.toDouble()),
    );
    var changed = 0;
    var all = 0;
    for (var y = box.top.ceil(); y < box.bottom.floor(); y++) {
      for (var x = box.left.ceil(); x < box.right.floor(); x++) {
        final at = (y * _width + x) * 4;
        all++;
        for (var channel = 0; channel < 3; channel++) {
          final by = _pixels[at + channel] - other._pixels[at + channel];
          if (by.abs() <= tolerance) continue;
          changed++;
          break;
        }
      }
    }
    return all == 0 ? 0 : changed / all;
  }

  /// Writes the frame to [path] as a picture, to look at.
  Future<void> save(WidgetTester tester, String path) async {
    await tester.runAsync(() async {
      final buffer = await ui.ImmutableBuffer.fromUint8List(_pixels);
      final descriptor = ui.ImageDescriptor.raw(
        buffer,
        width: _width,
        height: _height,
        pixelFormat: ui.PixelFormat.rgba8888,
      );
      final codec = await descriptor.instantiateCodec();
      final image = (await codec.getNextFrame()).image;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(path)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }
}
