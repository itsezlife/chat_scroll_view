/// What hiding a picture costs: how often it is blurred, how it is drawn and
/// when it asks for frames. And that it looks as one drawn the plain way.
///
/// **Seam:** the veil and its two parts over a painted picture, on a clock the
/// test ticks; the layers, the draws and the pixels they leave.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const Size _size = Size(240, 180);
const Key _shot = ValueKey('shot');

Widget _framed(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: RepaintBoundary(
      key: _shot,
      child: SizedBox.fromSize(size: _size, child: child),
    ),
  ),
);

// As sharp as a phone's screen.
const double _pixelRatio = 3;

void _onPhone(WidgetTester tester) {
  tester.view.devicePixelRatio = _pixelRatio;
  addTearDown(tester.view.reset);
}

Future<Uint8List> _pixels(WidgetTester tester) async {
  final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shot));
  final bytes = await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: _pixelRatio);
    final data = await image.toByteData();
    image.dispose();
    return data;
  });
  return bytes!.buffer.asUint8List();
}

// How far two pictures are apart: the mean and the largest step of a channel.
({double mean, int most}) _apart(Uint8List a, Uint8List b) {
  var sum = 0;
  var most = 0;
  for (var i = 0; i < a.length; i++) {
    final step = (a[i] - b[i]).abs();
    sum += step;
    most = math.max(most, step);
  }
  return (mean: sum / a.length, most: most);
}

// A picture of hard edges and strong colours, counting how often it is drawn.
class _Picture extends CustomPainter {
  _Picture({super.repaint});

  int paints = 0;

  @override
  void paint(Canvas canvas, Size size) {
    paints++;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          size.bottomRight(Offset.zero),
          [const Color(0xFF104080), const Color(0xFFF0C040)],
        ),
    );
    for (var i = 0; i < 9; i++) {
      canvas.drawCircle(
        Offset(
          size.width * (i % 3 + 0.5) / 3,
          size.height * (i ~/ 3 + 0.5) / 3,
        ),
        22,
        Paint()
          ..color = i.isEven
              ? const Color(0xFFFFFFFF)
              : const Color(0xFF901020),
      );
    }
  }

  @override
  bool shouldRepaint(_Picture oldDelegate) => false;
}

// The dust drawn the plain way, a circle for a particle.
class _Circles extends CustomPainter {
  const _Circles(this.look, this.seed, this.seconds);

  final MediaSpoilerLook look;
  final int seed;
  final double seconds;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(seed);
    final count = math.min(
      900,
      (size.width * size.height / look.areaPerParticle).round(),
    );
    for (var i = 0; i < count; i++) {
      final angle = random.nextDouble() * 2 * math.pi;
      final speed = look.speed * (0.5 + random.nextDouble());
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final radius =
          look.minParticleRadius +
          random.nextDouble() *
              (look.maxParticleRadius - look.minParticleRadius);
      final phase = random.nextDouble() * 2 * math.pi;
      canvas.drawCircle(
        Offset(
          (x + math.cos(angle) * speed * seconds) % size.width,
          (y + math.sin(angle) * speed * seconds) % size.height,
        ),
        radius,
        Paint()
          ..color = look.particleColor.withValues(
            alpha:
                look.particleColor.a *
                (0.35 + 0.65 * (0.5 + 0.5 * math.sin(phase + seconds * 2))),
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_Circles oldDelegate) => true;
}

// A clock that ticks when told to.
class _Clock implements MediaSpoilerClock {
  final List<ValueChanged<Duration>> followers = [];

  @override
  Duration now = Duration.zero;

  @override
  VoidCallback follow(
    ValueChanged<Duration> onTick, {
    required Duration frameInterval,
  }) {
    followers.add(onTick);
    return () => followers.remove(onTick);
  }

  Future<void> tick(WidgetTester tester) async {
    now += const Duration(milliseconds: 16);
    for (final follower in [...followers]) {
      follower(now);
    }
    await tester.pump();
  }
}

void main() {
  group('a baked blur', () {
    testWidgets('looks as one blurred in every frame', (tester) async {
      _onPhone(tester);
      await tester.pumpWidget(
        _framed(
          ClipRect(
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: 24,
                sigmaY: 24,
                tileMode: TileMode.mirror,
              ),
              child: CustomPaint(painter: _Picture(), size: _size),
            ),
          ),
        ),
      );
      final live = await _pixels(tester);
      await tester.pumpWidget(
        _framed(
          MediaBakedBlur(
            sigma: 24,
            child: CustomPaint(painter: _Picture(), size: _size),
          ),
        ),
      );
      final apart = _apart(live, await _pixels(tester));
      expect(apart.mean, lessThan(4));
      expect(apart.most, lessThan(16));
    });

    testWidgets('is made once, whatever repaints around it, and again when '
        'the picture changes', (tester) async {
      final around = ValueNotifier(0);
      final sharper = ValueNotifier(0);
      addTearDown(around.dispose);
      addTearDown(sharper.dispose);
      final picture = _Picture(repaint: sharper);
      final beside = _Picture(repaint: around);
      await tester.pumpWidget(
        _framed(
          Stack(
            fit: StackFit.expand,
            children: [
              MediaBakedBlur(sigma: 24, child: CustomPaint(painter: picture)),
              CustomPaint(painter: beside),
            ],
          ),
        ),
      );
      for (var i = 0; i < 10; i++) {
        around.value++;
        await tester.pump();
      }
      expect(beside.paints, 11);
      expect(picture.paints, 1);
      sharper.value++;
      await tester.pump();
      expect(picture.paints, 2);
    });

    testWidgets('fades without being made again, and without a layer', (
      tester,
    ) async {
      _onPhone(tester);
      final fade = AnimationController(vsync: tester, value: 1);
      addTearDown(fade.dispose);
      final picture = _Picture();
      await tester.pumpWidget(
        _framed(
          MediaBakedBlur(
            sigma: 24,
            opacity: fade,
            child: CustomPaint(painter: picture),
          ),
        ),
      );
      final full = await _pixels(tester);
      fade.value = 0.5;
      await tester.pump();
      final half = await _pixels(tester);
      expect(picture.paints, 1);
      expect(tester.layers.whereType<OpacityLayer>(), isEmpty);
      // The alpha of a pixel in the middle.
      const at = ((270 * 720) + 360) * 4 + 3;
      expect(full[at], 255);
      expect(half[at], closeTo(128, 2));
    });
  });

  group('the particles', () {
    const look = MediaSpoilerLook.android();
    final elapsed = ValueNotifier(const Duration(seconds: 7));
    tearDownAll(elapsed.dispose);

    testWidgets('are one draw, however many', (tester) async {
      await tester.pumpWidget(
        _framed(MediaSpoilerParticles(look: look, seed: 5, elapsed: elapsed)),
      );
      final dust = tester.renderObject(find.byType(MediaSpoilerParticles));
      expect(dust, paintsExactlyCountTimes(#drawRawAtlas, 1));
      expect(dust, paintsExactlyCountTimes(#drawCircle, 0));
    });

    testWidgets('look as a circle drawn for each', (tester) async {
      _onPhone(tester);
      const back = ColoredBox(color: Color(0xFF304050));
      Future<Uint8List> of(Widget dust) async {
        await tester.pumpWidget(
          _framed(Stack(fit: StackFit.expand, children: [back, dust])),
        );
        return _pixels(tester);
      }

      final circles = await of(
        const CustomPaint(painter: _Circles(look, 5, 7)),
      );
      final dust = await of(
        MediaSpoilerParticles(look: look, seed: 5, elapsed: elapsed),
      );
      final none = await of(const SizedBox());
      // Far nearer to the circles than nothing at all is.
      final apart = _apart(circles, dust).mean;
      expect(apart, lessThan(_apart(circles, none).mean / 5));
      expect(apart, lessThan(2));
    });

    testWidgets('are as many as the budget lets', (tester) async {
      Future<int> count(MediaSpoilerQuality quality) async {
        await tester.pumpWidget(
          _framed(
            MediaSpoilerParticles(
              look: look,
              seed: 5,
              elapsed: elapsed,
              quality: quality,
            ),
          ),
        );
        var found = 0;
        expect(
          tester.renderObject(find.byType(MediaSpoilerParticles)),
          paints..something((method, arguments) {
            if (method != #drawRawAtlas) return false;
            found = (arguments[3] as Int32List).length;
            return true;
          }),
        );
        return found;
      }

      // 240 × 180 over 60 a particle.
      expect(await count(const MediaSpoilerQuality.high()), 720);
      expect(await count(const MediaSpoilerQuality.average()), 600);
      expect(await count(const MediaSpoilerQuality.low()), 300);
    });
  });

  group('the veils of a surface', () {
    late _Clock clock;
    setUp(() => clock = _Clock());

    Widget veil({
      Animation<double> opacity = kAlwaysCompleteAnimation,
      CustomPainter? picture,
      bool moves = true,
    }) => MediaSpoilerVeil(
      clock: clock,
      seed: 5,
      opacity: opacity,
      moves: moves,
      child: CustomPaint(painter: picture ?? _Picture()),
    );

    testWidgets('blur their picture once, however long they move', (
      tester,
    ) async {
      final picture = _Picture();
      await tester.pumpWidget(_framed(veil(picture: picture)));
      for (var i = 0; i < 10; i++) {
        await clock.tick(tester);
      }
      expect(clock.followers, hasLength(1));
      expect(picture.paints, 1);
    });

    testWidgets('follow the clock only while they are seen', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _framed(
          ListView(
            controller: scroll,
            // Built, though out of sight.
            cacheExtent: 2000,
            children: [
              SizedBox(height: 100, child: veil()),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      );
      await clock.tick(tester);
      expect(clock.followers, hasLength(1));

      scroll.jumpTo(500);
      await tester.pump();
      await clock.tick(tester);
      await clock.tick(tester);
      expect(clock.followers, isEmpty);

      scroll.jumpTo(0);
      await tester.pump();
      expect(clock.followers, hasLength(1));
      await clock.tick(tester);
      await clock.tick(tester);
      expect(clock.followers, hasLength(1));
    });

    testWidgets('stop once they have faded out, and go on as they fade in', (
      tester,
    ) async {
      final fade = AnimationController(vsync: tester, value: 1);
      addTearDown(fade.dispose);
      await tester.pumpWidget(_framed(veil(opacity: fade)));
      await clock.tick(tester);
      expect(clock.followers, hasLength(1));
      fade.value = 0;
      await tester.pump();
      await clock.tick(tester);
      await clock.tick(tester);
      expect(clock.followers, isEmpty);
      fade.value = 0.5;
      await tester.pump();
      expect(clock.followers, hasLength(1));
    });

    testWidgets('stand still when told, under an instant speed, and with '
        'tickers off', (tester) async {
      for (final (still, isStill) in [
        (veil(moves: false), true),
        (
          ChromeMotionScope(speed: ChromeMotionSpeed.instant, child: veil()),
          true,
        ),
        (TickerMode(enabled: false, child: veil()), true),
        (veil(), false),
      ]) {
        await tester.pumpWidget(_framed(still));
        expect(clock.followers, isStill ? isEmpty : hasLength(1));
        await tester.pumpWidget(const SizedBox());
        expect(clock.followers, isEmpty);
      }
    });
  });
}
