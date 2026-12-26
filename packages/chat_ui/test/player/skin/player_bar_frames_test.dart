import 'package:chat_ui/src/player/skin/player_bar_frames.dart';
import 'package:chat_ui/src/player/skin/player_bar_specs.dart';
import 'package:chat_ui/src/player/skin/player_bar_text_view.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Duration _ms(int ms) => Duration(milliseconds: ms);

void main() {
  group('a title that gives way to the next', () {
    const motion = PlayerBarTextSwitch();

    // Eased with (cos((t + 1) π) + 1) / 2 over each part's own stretch.
    const table = [
      // ms, old wiped, old seen, new covered, new seen
      (0, 0.0, 1.0, 0.75, 0.0),
      (75, 0.2314, 1.0, 0.75, 0.0),
      (100, 0.375, 0.9330, 0.75, 0.0670),
      (150, 0.6402, 0.5, 0.6402, 0.5),
      (200, 0.75, 0.0670, 0.375, 0.9330),
      (225, 0.75, 0.0, 0.2314, 1.0),
      (300, 0.75, 0.0, 0.0, 1.0),
    ];
    for (final (ms, oldWipe, oldAlpha, newWipe, newAlpha) in table) {
      test('at $ms ms', () {
        final frame = PlayerBarTextFrame.at(motion, _ms(ms));
        expect(frame.oldWipe, closeTo(oldWipe, 0.001));
        expect(frame.oldAlpha, closeTo(oldAlpha, 0.001));
        expect(frame.newWipe, closeTo(newWipe, 0.001));
        expect(frame.newAlpha, closeTo(newAlpha, 0.001));
      });
    }

    test('a change during another goes on from where the new title was', () {
      final cut = PlayerBarTextFrame.at(motion, _ms(150));
      final next = PlayerBarTextFrame.at(motion, Duration.zero, from: cut);
      expect(next.oldWipe, cut.newWipe);
      expect(next.oldAlpha, cut.newAlpha);
      expect(next.newAlpha, 0);
    });

    test('takes as long as its last part', () {
      expect(motion.duration, _ms(300));
    });
  });

  group('the line', () {
    const spec = PlayerBarLineSpec();
    const size = Size(370, 36);
    for (final (progress, right) in const [
      (0.0, -1.0),
      (0.5, 185.0),
      (1.0, 371.0),
      (1.4, 371.0),
    ]) {
      test('ends at $right when $progress was heard', () {
        final frame = PlayerBarLineFrame.at(spec, size, progress: progress);
        expect(frame.rect, Rect.fromLTRB(-1, 34, right, 36));
        expect(frame.track, const Rect.fromLTRB(-1, 34, 371, 36));
      });
    }

    test('grows upwards under a pointer', () {
      final frame = PlayerBarLineFrame.at(spec, size, progress: 1, over: 0.5);
      expect(frame.rect.top, 33);
      expect(frame.rect.bottom, 36);
    });
  });

  group('a swipe', () {
    const spec = PlayerBarSwipeSpec();
    PlayerBarSwipeFrame at(
      double dx, {
      double velocity = 0,
      bool hasPrevious = true,
      bool hasNext = true,
    }) => PlayerBarSwipeFrame.at(
      spec,
      dx: dx,
      width: 200,
      hasPrevious: hasPrevious,
      hasNext: hasNext,
      velocity: velocity,
    );

    test('takes the text along and past the half goes on', () {
      expect(at(-90), const PlayerBarSwipeFrame(offset: -90, step: 0));
      expect(at(-110), const PlayerBarSwipeFrame(offset: -110, step: 1));
      expect(at(110), const PlayerBarSwipeFrame(offset: 110, step: -1));
    });

    test('a short quick one goes on too, a quick way back does not', () {
      expect(at(-40, velocity: -500).step, 1);
      expect(at(40, velocity: 500).step, -1);
      expect(at(-120, velocity: 500).step, 0);
    });

    test('resists where there is no neighbour', () {
      expect(
        at(-150, hasNext: false),
        const PlayerBarSwipeFrame(offset: -52.5, step: 0),
      );
      expect(at(150, hasPrevious: false, velocity: 900).step, 0);
    });
  });

  testWidgets('a title is wiped off from its own end, not from the line\'s', (
    tester,
  ) async {
    const key = ValueKey('line');
    Widget line(String title) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: 400,
            child: PlayerBarSwitchingLine(
              words: PlayerBarWords([(text: title, isStrong: false)]),
              of: title,
              style: const TextStyle(
                fontFamily: 'FlutterTest',
                fontSize: 20,
                color: Color(0xFFFFFFFF),
              ),
              strong: const TextStyle(),
              motion: const PlayerBarTextSwitch(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(line('AAAA'));
    await tester.pumpWidget(line('BB'));
    // The new one has not begun to come.
    await tester.pump(const Duration(milliseconds: 75));
    final render = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
    final data = await tester.runAsync(() async {
      final image = await render.toImage();
      return image.toByteData();
    });
    int alphaAt(int x) => data!.getUint8((10 * 400 + x) * 4 + 3);
    expect(alphaAt(4), 255);
    expect(alphaAt(78), lessThan(200), reason: 'its end goes first');
  });
}
