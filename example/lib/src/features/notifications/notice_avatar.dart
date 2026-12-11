import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// A sender's picture for a platform notification, when no photo is at
/// hand: their initials on a round fill picked by their name, drawn to a
/// PNG of [size] pixels (the platform scales it). Kept per name: a chat's
/// notification is posted again with every message.
final class NoticeAvatars {
  /// Avatars [size] pixels wide.
  NoticeAvatars({this.size = 128});

  /// The square's side, in pixels.
  final int size;

  // The fills a name picks from, by its hash.
  static const List<Color> _fills = [
    Color(0xFFE17076),
    Color(0xFFFAA774),
    Color(0xFFA695E7),
    Color(0xFF7BC862),
    Color(0xFF6EC9CB),
    Color(0xFF65AADD),
    Color(0xFFEE7AAE),
  ];

  final Map<String, Future<Uint8List?>> _$cache = {};

  /// [name]'s picture as PNG bytes; null when it could not be drawn.
  Future<Uint8List?> of(String name) =>
      _$cache.putIfAbsent(name, () => _draw(name));

  /// The initials of [name]: the first letters of its first two words.
  static String initialsOf(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    return words
        .take(2)
        .map((word) => String.fromCharCode(word.runes.first))
        .join()
        .toUpperCase();
  }

  Future<Uint8List?> _draw(String name) async {
    final side = size.toDouble();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    // A hash of its own: a String's hashCode changes between runs, and a
    // sender keeps their colour.
    final hash = name.codeUnits.fold(0, (h, c) => (h * 31 + c) & 0x7fffffff);
    final fill = _fills[hash % _fills.length];
    canvas.drawCircle(
      Offset(side / 2, side / 2),
      side / 2,
      Paint()..color = fill,
    );
    final text = TextPainter(
      text: TextSpan(
        text: initialsOf(name),
        style: TextStyle(
          color: const Color(0xFFFFFFFF),
          fontSize: side * 0.4,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(
      canvas,
      Offset((side - text.width) / 2, (side - text.height) / 2),
    );
    text.dispose();
    final picture = recorder.endRecording();
    final image = await picture.toImage(size, size);
    picture.dispose();
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      return bytes?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }
}
