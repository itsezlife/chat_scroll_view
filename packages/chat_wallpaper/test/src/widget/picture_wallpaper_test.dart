import 'dart:async';
import 'dart:ui' as ui;

import 'package:chat_wallpaper/chat_wallpaper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _codec = ChatWallpaperCodec();
const _teal = Color(0xFF206070);
const _beach = ChatWallpaper.picture('beach-1.jpg', _teal);

/// A picture that lands, or fails, when the test says so.
final class _Picture extends ImageProvider<_Picture> {
  final Completer<ui.Image> landed = Completer();
  int loads = 0;

  void land(ui.Image image) => landed.complete(image);

  @override
  Future<_Picture> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Picture key, ImageDecoderCallback decode) {
    loads++;
    return OneFrameImageStreamCompleter(
      landed.future.then((image) => ImageInfo(image: image)),
    );
  }
}

/// Three upright bands, 30 × 10: red, green, blue.
ui.Image _bands() {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (final (i, color) in const [
    Color(0xFFFF0000),
    Color(0xFF00FF00),
    Color(0xFF0000FF),
  ].indexed) {
    canvas.drawRect(Rect.fromLTWH(i * 10, 0, 10, 10), Paint()..color = color);
  }
  final picture = recorder.endRecording();
  final image = picture.toImageSync(30, 10);
  picture.dispose();
  return image;
}

Widget _host(
  Map<String, ImageProvider> pictures, {
  bool isShown = true,
  bool isWarm = false,
  bool isStill = false,
}) {
  final view = Center(
    child: SizedBox.square(
      dimension: 100,
      child: isShown ? const ChatWallpaperView(wallpaper: _beach) : null,
    ),
  );
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(disableAnimations: isStill),
      child: ChatWallpaperPictures(
        pictures: pictures,
        child: isWarm
            ? ChatWallpaperWarmUp(wallpapers: const [_beach], child: view)
            : view,
      ),
    ),
  );
}

Future<Color> _pixel(WidgetTester tester, Offset at) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find
        .descendant(
          of: find.byType(ChatWallpaperView),
          matching: find.byType(RepaintBoundary),
        )
        .first,
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = (await image.toByteData())!;
    final start = (at.dy.toInt() * image.width + at.dx.toInt()) * 4;
    image.dispose();
    return Color.fromARGB(
      bytes.getUint8(start + 3),
      bytes.getUint8(start),
      bytes.getUint8(start + 1),
      bytes.getUint8(start + 2),
    );
  }))!;
}

void main() {
  tearDown(() {
    imageCache
      ..clear()
      ..clearLiveImages();
  });

  test('its colour stands for the picture, and nothing of it moves', () {
    expect(_beach.colors, [_teal]);
    expect(_beach.averageColor, _teal);
    expect(_beach.isDark, isFalse);
    expect(_beach.serviceTone, const ChatWallpaper.solid(_teal).serviceTone);
    expect(_beach.freeformFill, isNull);
    expect(WallpaperServiceShade.of(_beach, darkTheme: true), isNull);
    expect(_beach.withoutPattern, _beach);
    expect(_beach, const ChatWallpaper.picture('beach-1.jpg', _teal));
    expect(_beach, isNot(const ChatWallpaper.picture('beach-2.jpg', _teal)));
    expect(_beach, isNot(const ChatWallpaper.solid(_teal)));
  });

  group('as a string', () {
    test('there and back', () {
      expect(_codec.encode(_beach), 'beach-1.jpg?picture_color=206070');
      expect(_codec.decode(_codec.encode(_beach)), _beach);
    });

    test('an id that would not come back is refused', () {
      for (final id in ['', 'a/b', 'a?b', 'a b']) {
        expect(
          () => _codec.encode(ChatWallpaper.picture(id, _teal)),
          throwsArgumentError,
          reason: id,
        );
      }
    });

    for (final input in [
      '?picture_color=206070',
      'a/b?picture_color=206070',
      'beach?picture_color=',
      'beach?picture_color=2060',
      'beach?picture_color=206070-102030',
      'beach?picture_color=206070&intensity=50',
      'beach?picture_color=206070&rotation=45',
      'beach?picture_color=206070&picture_color=206070',
    ]) {
      test('rejects "$input"', () {
        expect(() => _codec.decode(input), throwsFormatException);
      });
    }
  });

  testWidgets('its colour, then the picture, cover-fit and centred', (
    tester,
  ) async {
    final picture = _Picture();
    await tester.pumpWidget(_host({'beach-1.jpg': picture}));
    expect(await _pixel(tester, const Offset(50, 50)), _teal);

    picture.land(_bands());
    await tester.pump();
    await tester.pump();
    await tester.pump(ChatWallpaperView.patternFadeDuration ~/ 2);
    expect(
      await _pixel(tester, const Offset(50, 50)),
      isNot(anyOf(_teal, const Color(0xFF00FF00))),
    );
    await tester.pumpAndSettle();
    // The middle band covers the square.
    for (final at in const [Offset(8, 8), Offset(50, 50), Offset(91, 91)]) {
      expect(await _pixel(tester, at), const Color(0xFF00FF00));
    }
  });

  testWidgets('without animations it is there at once', (tester) async {
    final picture = _Picture();
    await tester.pumpWidget(_host({'beach-1.jpg': picture}, isStill: true));
    picture.land(_bands());
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(await _pixel(tester, const Offset(50, 50)), const Color(0xFF00FF00));
  });

  testWidgets('without the picture its colour stays', (tester) async {
    await tester.pumpWidget(_host(const {}));
    expect(await _pixel(tester, const Offset(50, 50)), _teal);

    final broken = _Picture();
    await tester.pumpWidget(_host({'beach-1.jpg': broken}));
    broken.landed.completeError(StateError('gone'));
    await tester.pumpAndSettle();
    expect(await _pixel(tester, const Offset(50, 50)), _teal);
  });

  testWidgets('warm, it is there on the first frame', (tester) async {
    final picture = _Picture();
    final pictures = {'beach-1.jpg': picture};
    await tester.pumpWidget(_host(pictures, isShown: false, isWarm: true));
    picture.land(_bands());
    await tester.pump();
    imageCache.clear();

    await tester.pumpWidget(_host(pictures, isWarm: true));
    expect(await _pixel(tester, const Offset(50, 50)), const Color(0xFF00FF00));
    expect(picture.loads, 1);
  });
}
