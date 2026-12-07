import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const Color _ink = Color(0xFF000000);
const Size _box = Size.square(24);
const List<double> _ratios = [1, 2, 3];
const Duration _frame = Duration(milliseconds: 16);

const ChromeBackGlyph _back = ChromeBackGlyph();
const ChromeMenuGlyph _menu = ChromeMenuGlyph();
const ChromeSearchGlyph _search = ChromeSearchGlyph();
const ChromeCloseGlyph _close = ChromeCloseGlyph();
const ChromeChevronGlyph _chevron = ChromeChevronGlyph();
const ChromePlayPauseGlyph _playPause = ChromePlayPauseGlyph();

// A family with its states. Its methods build controllers and poses of
// the family's own state type, which a loop over every family (typed by
// `Enum`) could not.
final class _Family<S extends Enum> {
  const _Family(this.glyph, this.states);

  final ChromeMorphGlyph<S> glyph;
  final List<S> states;

  ChromeMorphGlyphController<S> controller(S state) =>
      ChromeMorphGlyphController<S>(glyph: glyph, state: state);

  ChromeMorphGlyphPose<S> between(S from, S to, double value, Duration? spin) =>
      ChromeMorphGlyphPose<S>.between(from, to, value, spin: spin);

  ChromeMorphGlyphPose<S> settled(S state, Duration? spin) =>
      ChromeMorphGlyphPose<S>(state, spin: spin);

  void go(ChromeMorphGlyphController<S> controller, S state) =>
      controller.go(state);

  @override
  String toString() => glyph.runtimeType.toString();
}

const _Family<ChromeBackGlyphState> _backFamily = _Family(
  _back,
  ChromeBackGlyphState.values,
);
const _Family<ChromeMenuGlyphState> _menuFamily = _Family(
  _menu,
  ChromeMenuGlyphState.values,
);
const _Family<ChromeSearchGlyphState> _searchFamily = _Family(
  _search,
  ChromeSearchGlyphState.values,
);
const _Family<ChromeCloseGlyphState> _closeFamily = _Family(
  _close,
  ChromeCloseGlyphState.values,
);
const _Family<ChromeChevronGlyphState> _chevronFamily = _Family(
  _chevron,
  ChromeChevronGlyphState.values,
);

const _Family<ChromePlayPauseGlyphState> _playPauseFamily = _Family(
  _playPause,
  ChromePlayPauseGlyphState.values,
);

// Every family, for the tables.
const List<_Family<Enum>> _families = [
  _backFamily,
  _menuFamily,
  _searchFamily,
  _closeFamily,
  _chevronFamily,
  _playPauseFamily,
];

// The largest distance a point moves between two frames of one shape. A
// stroke collapsed in both is not drawn in either, wherever it sits; with
// [appearing], neither is one that shows in only one of them (it grows out
// of a point or shrinks into one, and that point is anywhere).
double _jump(
  List<List<Offset>> a,
  List<List<Offset>> b, {
  bool appearing = false,
}) {
  var most = 0.0;
  for (var i = 0; i < a.length; i++) {
    switch ((
      ChromeMorphGlyph.isCollapsed(a[i]),
      ChromeMorphGlyph.isCollapsed(b[i]),
    )) {
      case (true, true):
        continue;
      case (true, false) || (false, true) when appearing:
        continue;
      case _:
    }
    for (var j = 0; j < a[i].length; j++) {
      most = math.max(most, (a[i][j] - b[i][j]).distance);
    }
  }
  return most;
}

List<int> _shape(List<List<Offset>> strokes) => [
  for (final s in strokes) s.length,
];

// Runs [controller] in frames until [done] or [limit] passes, checking each
// frame for [check]; returns the time it took.
Duration _run<S extends Enum>(
  ChromeMorphGlyphController<S> controller, {
  required bool Function() done,
  Duration limit = const Duration(seconds: 12),
  void Function(List<List<Offset>> before, List<List<Offset>> after)? check,
}) {
  var time = Duration.zero;
  while (!done() && time < limit) {
    final before = controller.glyph.strokesOf(controller.value);
    controller.advance(_frame);
    time += _frame;
    check?.call(before, controller.glyph.strokesOf(controller.value));
  }
  return time;
}

bool _settledAt<S extends Enum>(
  ChromeMorphGlyphController<S> controller,
  Enum state,
) =>
    controller.state == state &&
    controller.value.to == state &&
    controller.value.isSettled;

// Plays [script] on a controller of [family] in frames of [frame]: each
// state is asked for once the one before has settled and been held (a
// spinner long enough for its arc to come round past its start), and
// [each] sees every frame drawn, with the time into the script.
Future<void> _frames(
  _Family<Enum> family,
  List<Enum> script,
  Duration frame,
  Future<void> Function(ChromeMorphGlyphPose<Enum> pose, int ms) each,
) async {
  final controller = family.controller(script.first);
  try {
    var time = Duration.zero;
    Future<void> hold(Duration span) async {
      final until = time + span;
      while (time < until) {
        await each(controller.value, time.inMilliseconds);
        controller.advance(frame);
        time += frame;
      }
    }

    for (final state in script.skip(1)) {
      await hold(
        family.glyph.spins(controller.value.to)
            ? const Duration(milliseconds: 1300)
            : const Duration(milliseconds: 100),
      );
      family.go(controller, state);
      final limit = time + const Duration(seconds: 12);
      while (!_settledAt(controller, state) && time < limit) {
        await each(controller.value, time.inMilliseconds);
        controller.advance(frame);
        time += frame;
      }
    }
    await hold(const Duration(milliseconds: 100));
  } finally {
    controller.dispose();
  }
}

// The length of the polyline [stroke], in grid units.
double _length(List<Offset> stroke) {
  var total = 0.0;
  for (var i = 1; i < stroke.length; i++) {
    total += (stroke[i] - stroke[i - 1]).distance;
  }
  return total;
}

// --- Pixels ------------------------------------------------------------------

Future<int> _protrusion(
  void Function(Canvas canvas, Size size) actual,
  void Function(Canvas canvas, Size size) ideal,
  double ratio, {
  Size size = _box,
}) async => StrokeGlyphPixels.protrusion(
  await StrokeGlyphPixels.coverage(actual, size, pixelRatio: ratio),
  await StrokeGlyphPixels.coverage(ideal, size, pixelRatio: ratio),
);

// [path] on a [grid] square fitted to the canvas, stroked [weight] wide with
// round joins and caps: the shape a glyph should cover.
void Function(Canvas, Size) _ideal(
  Path path, {
  double grid = 24,
  double weight = 2,
}) => (canvas, size) {
  final scale = size.shortestSide / grid;
  canvas
    ..save()
    ..translate(
      (size.width - grid * scale) / 2,
      (size.height - grid * scale) / 2,
    )
    ..scale(scale)
    ..drawPath(path, ChromeStrokeGlyph.strokePaint(_ink, weight: weight))
    ..restore();
};

Path _polylines(List<List<Offset>> strokes) =>
    ChromeStrokeGlyph.polylines(strokes).path;

Offset _dir(double degrees) => Offset.fromDirection(degrees * math.pi / 180);

// A round part as the glyphs draw it: 48 points evenly along the arc. A
// polyline and a true curve antialias differently along their whole length
// (by a little each way), so the ideal takes the glyph's own points there:
// what the pixel checks compare is the joints.
List<Offset> _ring(
  Offset centre,
  double radius, {
  double from = 0,
  double sweep = 2 * math.pi,
}) => [
  for (var i = 0; i < 48; i++)
    centre + Offset.fromDirection(from + sweep * i / 47, radius),
];

void main() {
  group('poses', () {
    for (final _Family(:glyph, :states) in _families) {
      test('${glyph.runtimeType}: every pose has one shape, and a morph '
          'starts and ends on its settled states', () {
        final shape = _shape(
          glyph.strokesAt(states.first, states.first, 1, null),
        );
        for (final from in states) {
          for (final to in states) {
            for (final value in const [0.0, 0.25, 0.5, 0.75, 1.0]) {
              final strokes = glyph.strokesAt(from, to, value, null);
              expect(_shape(strokes), shape, reason: '$from → $to at $value');
            }
            if (from == to) continue;
            expect(
              _jump(
                glyph.strokesAt(from, to, 0, null),
                glyph.strokesAt(from, from, 1, null),
              ),
              lessThan(1e-6),
              reason: '$from → $to starts on $from',
            );
            expect(
              _jump(
                glyph.strokesAt(from, to, 1, null),
                glyph.strokesAt(to, to, 1, null),
              ),
              lessThan(1e-6),
              reason: '$from → $to ends on $to',
            );
          }
        }
      });
    }

    test('the play glyph leans back, then turns a quarter as it flattens '
        'into the bars', () {
      // (progress toward pause, shape, degrees).
      final table = <(double, double, double)>[
        (0, 0, 0),
        (0.1, 0, -5 * Curves.easeInOut.transform(0.5)),
        (0.2, 0, -5),
        (0.332, 0, -5 + 95 * Curves.easeInOut.transform(66 / 384)),
        (0.5, 84 / 217, -5 + 95 * Curves.easeInOut.transform(150 / 384)),
        (0.766, 1, -5 + 95 * Curves.easeInOut.transform(283 / 384)),
        (0.968, 1, 90),
        (1, 1, 90),
      ];
      for (final (p, shape, degrees) in table) {
        final (s, d) = ChromePlayPauseGlyph.poseAt(p);
        expect(s, closeTo(shape, 1e-9), reason: 'shape at $p');
        expect(d, closeTo(degrees, 1e-9), reason: 'turn at $p');
      }
      // Toward play runs the same timeline backwards.
      for (final value in const [0.0, 0.3, 0.6, 1.0]) {
        expect(
          _jump(
            _playPause.strokesAt(
              ChromePlayPauseGlyphState.pause,
              ChromePlayPauseGlyphState.play,
              value,
              null,
            ),
            _playPause.strokesAt(
              ChromePlayPauseGlyphState.play,
              ChromePlayPauseGlyphState.pause,
              1 - value,
              null,
            ),
          ),
          lessThan(1e-9),
        );
      }
      // The top half becomes the right bar, the bottom half the left.
      final bars = _playPause.strokesAt(
        ChromePlayPauseGlyphState.pause,
        ChromePlayPauseGlyphState.pause,
        1,
        null,
      );
      final top = _playPause
          .strokesAt(
            ChromePlayPauseGlyphState.play,
            ChromePlayPauseGlyphState.play,
            1,
            null,
          )
          .first;
      expect(top.every((p) => p.dy <= 12 + 1e-9), isTrue);
      expect(bars.first.every((p) => p.dx >= 14 - 1e-9), isTrue);
      expect(bars.last.every((p) => p.dx <= 10 + 1e-9), isTrue);
      // Each bar is closed.
      for (final bar in bars) {
        expect(bar.first - bar.last, within(distance: 1e-9, from: Offset.zero));
      }
    });

    test('the close glyph winds in and out over one cycle', () {
      List<List<Offset>> at(int ms) => _close.strokesAt(
        ChromeCloseGlyphState.progress,
        ChromeCloseGlyphState.progress,
        1,
        Duration(milliseconds: ms),
      );
      final x = _close.strokesAt(
        ChromeCloseGlyphState.close,
        ChromeCloseGlyphState.close,
        1,
        null,
      );
      // At the start and the end of a cycle, the X.
      expect(_jump(at(0), x), lessThan(1e-6));
      expect(_jump(at(1000), x), lessThan(1e-6));
      // Half way, every arm in and the ring whole: the second stroke is the
      // ring alone, closed where the last arm was.
      final half = at(500);
      expect(ChromeMorphGlyph.isCollapsed(half.first), isTrue);
      final ring = half.last;
      expect(ring.first - ring.last, within(distance: 1e-6, from: Offset.zero));
      expect(
        ring.first,
        within(
          distance: 1e-6,
          from: const Offset(12, 12) + Offset.fromDirection(-math.pi / 4, 8),
        ),
      );
    });
  });

  group('state machine', () {
    // Each family's requests from each settled state: whether the morph
    // waits before it starts, and whether the reached state spins on.
    final table = <(_Family<Enum>, Enum, Enum, bool, bool)>[
      (
        _backFamily,
        ChromeBackGlyphState.back,
        ChromeBackGlyphState.close,
        false,
        false,
      ),
      (
        _backFamily,
        ChromeBackGlyphState.close,
        ChromeBackGlyphState.back,
        false,
        false,
      ),
      (
        _menuFamily,
        ChromeMenuGlyphState.menu,
        ChromeMenuGlyphState.back,
        false,
        false,
      ),
      (
        _menuFamily,
        ChromeMenuGlyphState.back,
        ChromeMenuGlyphState.menu,
        false,
        false,
      ),
      (
        _chevronFamily,
        ChromeChevronGlyphState.up,
        ChromeChevronGlyphState.down,
        false,
        false,
      ),
      (
        _chevronFamily,
        ChromeChevronGlyphState.down,
        ChromeChevronGlyphState.up,
        false,
        false,
      ),
      (
        _playPauseFamily,
        ChromePlayPauseGlyphState.play,
        ChromePlayPauseGlyphState.pause,
        false,
        false,
      ),
      (
        _playPauseFamily,
        ChromePlayPauseGlyphState.pause,
        ChromePlayPauseGlyphState.play,
        false,
        false,
      ),
      // Busy comes after its delay.
      (
        _searchFamily,
        ChromeSearchGlyphState.search,
        ChromeSearchGlyphState.progress,
        true,
        true,
      ),
      (
        _searchFamily,
        ChromeSearchGlyphState.back,
        ChromeSearchGlyphState.progress,
        true,
        true,
      ),
      (
        _searchFamily,
        ChromeSearchGlyphState.search,
        ChromeSearchGlyphState.back,
        false,
        false,
      ),
      (
        _searchFamily,
        ChromeSearchGlyphState.back,
        ChromeSearchGlyphState.search,
        false,
        false,
      ),
      // Leaving busy waits for the arc.
      (
        _searchFamily,
        ChromeSearchGlyphState.progress,
        ChromeSearchGlyphState.search,
        true,
        false,
      ),
      (
        _searchFamily,
        ChromeSearchGlyphState.progress,
        ChromeSearchGlyphState.back,
        true,
        false,
      ),
      // The X spins at once and stops at a cycle's end.
      (
        _closeFamily,
        ChromeCloseGlyphState.close,
        ChromeCloseGlyphState.progress,
        false,
        true,
      ),
      (
        _closeFamily,
        ChromeCloseGlyphState.progress,
        ChromeCloseGlyphState.close,
        true,
        false,
      ),
    ];

    for (final (family, from, to, waits, spinsAfter) in table) {
      final glyph = family.glyph;
      test('$family ${from.name} → ${to.name}', () {
        final controller = family.controller(from);
        addTearDown(controller.dispose);
        // A spinning state has spun a while (a third of a cycle in).
        if (glyph.spins(from)) {
          controller.advance(const Duration(milliseconds: 333));
        }
        final before = glyph.strokesOf(controller.value);
        controller.go(to);
        expect(controller.state, to);
        // The request moves nothing yet.
        expect(
          _jump(glyph.strokesOf(controller.value), before),
          lessThan(1e-6),
        );

        controller.advance(_frame);
        final started =
            !controller.value.isSettled || controller.value.to == to;
        expect(started, !waits, reason: 'waits: $waits');

        final took = _run(
          controller,
          done: () => controller.value.isSettled && controller.value.to == to,
          // A morph moves smoothly: no point leaps across the glyph in a
          // frame.
          check: (a, b) => expect(_jump(a, b, appearing: true), lessThan(8)),
        );
        expect(took, lessThan(const Duration(seconds: 12)));
        expect(controller.value.to, to);
        expect(controller.isActive, spinsAfter);
        expect(controller.value.spin != null, spinsAfter);
      });
    }

    test('a quick busy never shows', () {
      final controller = ChromeMorphGlyphController(
        glyph: _search,
        state: ChromeSearchGlyphState.search,
      )..go(ChromeSearchGlyphState.progress);
      addTearDown(controller.dispose);
      controller
        ..advance(const Duration(milliseconds: 32))
        ..go(ChromeSearchGlyphState.search);
      expect(controller.state, ChromeSearchGlyphState.search);
      expect(controller.isActive, isFalse);
      expect(
        controller.value,
        const ChromeMorphGlyphPose(ChromeSearchGlyphState.search),
      );
    });

    test('a spinner asked back before it leaves keeps spinning', () {
      final controller = ChromeMorphGlyphController(
        glyph: _close,
        state: ChromeCloseGlyphState.progress,
      );
      addTearDown(controller.dispose);
      controller
        ..advance(const Duration(milliseconds: 300))
        ..go(ChromeCloseGlyphState.close)
        ..advance(const Duration(milliseconds: 100))
        ..go(ChromeCloseGlyphState.progress);
      controller.advance(const Duration(milliseconds: 800));
      expect(controller.value.to, ChromeCloseGlyphState.progress);
      expect(controller.value.spin, const Duration(milliseconds: 1200));
    });

    test('the search glyph leaves busy where the next shape starts', () {
      final controller = ChromeMorphGlyphController(
        glyph: _search,
        state: ChromeSearchGlyphState.progress,
      );
      addTearDown(controller.dispose);
      controller
        ..advance(const Duration(milliseconds: 400))
        ..go(ChromeSearchGlyphState.back);
      _run(controller, done: () => !controller.value.isSettled);
      // Where the morph starts, the arc covers the chevron's start (0°).
      final (head, tail) = ChromeSearchGlyph.segmentsAt(
        controller.value.spin!.inMilliseconds % 5400,
      );
      final from = (180 + tail) % 360;
      final to = (180 + head) % 360;
      expect(from > to || from == 0 || to == 0, isTrue);
    });

    test('a request mid-morph moves on from the frame on screen', () {
      for (final family in _families) {
        final _Family(:glyph, :states) = family;
        final controller = family.controller(states.first);
        addTearDown(controller.dispose);
        controller.go(states[1]);
        // Into the morph (past any delay), not yet settled.
        _run(
          controller,
          done: () =>
              !controller.value.isSettled && controller.value.value > 0.3,
        );
        if (controller.value.isSettled) continue; // the X has no morph
        final onScreen = glyph.strokesOf(controller.value);
        controller.go(states.first);
        expect(
          _jump(glyph.strokesOf(controller.value), onScreen),
          lessThan(1e-6),
          reason: '${glyph.runtimeType} keeps the drawn frame',
        );
        controller.advance(_frame);
        expect(
          _jump(glyph.strokesOf(controller.value), onScreen),
          lessThan(4),
          reason: '${glyph.runtimeType} moves on from it',
        );
        _run(controller, done: () => controller.value.isSettled);
        expect(controller.value.to, states.first);
        expect(controller.value.origin, isNull);
      }
    });

    test('instant speed lands at once and stills the spinner', () {
      final controller = ChromeMorphGlyphController(
        glyph: _close,
        state: ChromeCloseGlyphState.close,
        speed: ChromeMotionSpeed.instant,
      )..go(ChromeCloseGlyphState.progress);
      addTearDown(controller.dispose);
      expect(controller.isActive, isFalse);
      expect(controller.value.spin, _close.stillSpin);
      controller.go(ChromeCloseGlyphState.close);
      expect(
        controller.value,
        const ChromeMorphGlyphPose(ChromeCloseGlyphState.close),
      );
    });
  });

  group('pixels', () {
    // The settled states against their shapes drawn by hand.
    const pivot = Offset(12 - 0.66, 12);
    final settled =
        <(String, void Function(Canvas, Size), void Function(Canvas, Size))>[
          (
            'back arrow',
            (c, s) => _back.paint(
              c,
              s,
              _ink,
              const ChromeMorphGlyphPose(ChromeBackGlyphState.back),
            ),
            _ideal(
              _polylines([
                [
                  pivot + const Offset(0, -6.5),
                  pivot + const Offset(-7.25, 0),
                  pivot + const Offset(0, 6.5),
                ],
                [pivot + const Offset(-6.75, 0), pivot + const Offset(7, 0)],
              ]),
            ),
          ),
          (
            'back X',
            (c, s) => _back.paint(
              c,
              s,
              _ink,
              const ChromeMorphGlyphPose(ChromeBackGlyphState.close),
            ),
            _ideal(
              _polylines([
                [pivot + _dir(45) * 8, pivot + _dir(225) * 8],
                [pivot + _dir(135) * 8, pivot + _dir(315) * 8],
              ]),
            ),
          ),
          (
            'menu bars',
            (c, s) => _menu.paint(
              c,
              s,
              _ink,
              const ChromeMorphGlyphPose(ChromeMenuGlyphState.menu),
            ),
            _ideal(
              _polylines([
                for (final y in const [7.0, 12.0, 17.0])
                  [Offset(4, y), Offset(20, y)],
              ]),
            ),
          ),
          (
            'menu back',
            (c, s) => _menu.paint(
              c,
              s,
              _ink,
              const ChromeMorphGlyphPose(ChromeMenuGlyphState.back),
            ),
            _ideal(
              _polylines(const [
                [Offset(12.5, 5.25), Offset(5, 12), Offset(12.5, 18.75)],
                [Offset(19.5, 12), Offset(5, 12)],
              ]),
            ),
          ),
          (
            'search magnifier',
            (c, s) => _search.paint(
              c,
              s,
              _ink,
              const ChromeMorphGlyphPose(ChromeSearchGlyphState.search),
            ),
            _ideal(
              Path()
                ..addPolygon(_ring(const Offset(10.656, 10.656), 4.992), true)
                ..addPath(
                  _polylines([
                    [
                      const Offset(12, 12) + _dir(45) * 9.936,
                      const Offset(12, 12) + _dir(45) * 3.792,
                    ],
                  ]),
                  Offset.zero,
                ),
              weight: 1.333,
            ),
          ),
          (
            'search back',
            (c, s) => _search.paint(
              c,
              s,
              _ink,
              const ChromeMorphGlyphPose(ChromeSearchGlyphState.back),
            ),
            _ideal(
              _polylines(const [
                [Offset(11.6664, 6), Offset(5.7816, 12), Offset(11.6664, 18)],
                [Offset(18.3312, 12), Offset(5.7816, 12)],
              ]),
              weight: 1.333,
            ),
          ),
          (
            'close X',
            (c, s) => _close.paint(
              c,
              s,
              _ink,
              const ChromeMorphGlyphPose(ChromeCloseGlyphState.close),
            ),
            _ideal(
              _polylines([
                [
                  const Offset(12, 12) + _dir(45) * 8,
                  const Offset(12, 12) + _dir(225) * 8,
                ],
                [
                  const Offset(12, 12) + _dir(135) * 8,
                  const Offset(12, 12) + _dir(315) * 8,
                ],
              ]),
            ),
          ),
          (
            'play triangle',
            (c, s) => _playPause.paint(
              c,
              s,
              _ink,
              const ChromeMorphGlyphPose(ChromePlayPauseGlyphState.play),
            ),
            // Two halves, each from the back edge's middle round its corner
            // to the tip, where their round caps make one round tip.
            _ideal(
              _polylines(const [
                [Offset(6, 12), Offset(6, 4), Offset(20, 12)],
                [Offset(6, 12), Offset(6, 20), Offset(20, 12)],
              ]),
            ),
          ),
          (
            'pause bars',
            (c, s) => _playPause.paint(
              c,
              s,
              _ink,
              const ChromeMorphGlyphPose(ChromePlayPauseGlyphState.pause),
            ),
            _ideal(
              Path()
                ..addRect(const Rect.fromLTRB(6, 4, 10, 20))
                ..addRect(const Rect.fromLTRB(14, 4, 18, 20)),
            ),
          ),
          (
            'close busy',
            (c, s) => _close.paint(
              c,
              s,
              _ink,
              const ChromeMorphGlyphPose(
                ChromeCloseGlyphState.progress,
                spin: Duration(milliseconds: 375),
              ),
            ),
            _ideal(
              Path()
                ..moveTo(12, 12)
                ..lineTo(12 + 8 * math.sqrt1_2, 12 - 8 * math.sqrt1_2)
                ..addPolygon(
                  _ring(
                    const Offset(12, 12),
                    8,
                    from: -math.pi / 4,
                    sweep: 1.5 * math.pi,
                  ),
                  false,
                ),
            ),
          ),
        ];

    for (final ratio in _ratios) {
      test(
        'settled glyphs cover no more than their shapes at ${ratio}x',
        () async {
          for (final (name, actual, ideal) in settled) {
            expect(await _protrusion(actual, ideal, ratio), 0, reason: name);
          }
          for (final state in ChromeChevronGlyphState.values) {
            final down = state == ChromeChevronGlyphState.down;
            expect(
              await _protrusion(
                (c, s) =>
                    _chevron.paint(c, s, _ink, ChromeMorphGlyphPose(state)),
                _ideal(
                  _polylines([
                    [
                      Offset(4.5, down ? 10 : 16),
                      Offset(13, down ? 18 : 8),
                      Offset(21.5, down ? 10 : 16),
                    ],
                  ]),
                  grid: 26,
                ),
                ratio,
                size: const Size.square(26),
              ),
              0,
              reason: '$state',
            );
          }
        },
      );

      test('mid-morph frames are one path at ${ratio}x', () async {
        for (final family in _families) {
          final _Family(:glyph, :states) = family;
          for (final from in states) {
            for (final to in states) {
              if (from == to) continue;
              for (final value in const [0.25, 0.5, 0.75]) {
                final pose = family.between(
                  from,
                  to,
                  value,
                  glyph.spins(from) || glyph.spins(to)
                      ? const Duration(milliseconds: 900)
                      : null,
                );
                final strokes = [
                  for (final s in glyph.strokesOf(pose))
                    if (!ChromeMorphGlyph.isCollapsed(s)) s,
                ];
                expect(
                  await _protrusion(
                    (c, s) => glyph.paint(c, s, _ink, pose),
                    _ideal(
                      _polylines(strokes),
                      grid: glyph.grid,
                      weight: glyph.weight,
                    ),
                    ratio,
                  ),
                  0,
                  reason: '${glyph.runtimeType} $from → $to at $value',
                );
              }
            }
          }
        }
      });
    }

    test('the back glyph turns on its geometry, the head one stroke through '
        'its tip', () async {
      // The arrow at r on its way to the X, before the turn: the wings 7
      // (a half stroke short) to 8 out from a tip that runs from 7.25
      // behind the pivot to the pivot, the shaft from 6.75 behind to a
      // stroke short of 8 ahead, all turned by 135 degrees times r.
      void ideal(Canvas canvas, double r) {
        double lerp(double a, double b) => a + (b - a) * r;
        final endY = lerp(7, 8) - 0.5 * (1 - r);
        canvas
          ..translate(12 - 0.66, 12)
          ..rotate(r * 135 * math.pi / 180)
          ..drawPath(
            _polylines([
              [Offset(0, -endY), Offset(lerp(-7.25, 0), 0), Offset(0, endY)],
              [Offset(lerp(-6.75, -8), 0), Offset(8 - (1 - r), 0)],
            ]),
            ChromeStrokeGlyph.strokePaint(_ink),
          );
      }

      for (final r in const [0.0, 0.35, 0.7, 1.0]) {
        for (final ratio in _ratios) {
          expect(
            await _protrusion(
              (c, s) => _back.paint(
                c,
                s,
                _ink,
                ChromeMorphGlyphPose.between(
                  ChromeBackGlyphState.back,
                  ChromeBackGlyphState.close,
                  r,
                ),
              ),
              (c, _) => ideal(c, r),
              ratio,
            ),
            0,
            reason: 'at $r, ${ratio}x',
          );
        }
      }
    });

    // Frame by frame through a script of requests, at 30 and 60 frames a
    // second: a stroke short enough to draw as a dot (shorter than the
    // stroke is wide) lies under the frame's other ink, every frame draws
    // something, and the frame the script settles on is the settled pose's
    // pixels exactly.
    for (final (name, family, script) in <(String, _Family<Enum>, List<Enum>)>[
      (
        'search ↔ back',
        _searchFamily,
        const [
          ChromeSearchGlyphState.search,
          ChromeSearchGlyphState.back,
          ChromeSearchGlyphState.search,
        ],
      ),
      (
        'search ↔ busy ↔ back',
        _searchFamily,
        const [
          ChromeSearchGlyphState.search,
          ChromeSearchGlyphState.progress,
          ChromeSearchGlyphState.back,
          ChromeSearchGlyphState.progress,
          ChromeSearchGlyphState.search,
        ],
      ),
      for (final family in _families)
        if (family != _searchFamily)
          (
            '$family through its states',
            family,
            [...family.states, ...family.states.reversed.skip(1)],
          ),
    ]) {
      test('$name: strokes come and go only as dots, and every frame '
          'draws', () async {
        final glyph = family.glyph;
        // Drawn at the display's rates; the comings and goings are read at
        // a finer one, where a stroke moves less than its width a frame,
        // so one that appears or vanishes long is a pop, not a fast frame.
        for (final fps in const [30, 60, 240]) {
          final frame = Duration(microseconds: 1000000 ~/ fps);
          List<List<Offset>>? before;
          await _frames(family, script, frame, (pose, at) async {
            final strokes = glyph.strokesOf(pose);
            final where = '$at ms at $fps fps ($pose)';
            if (fps < 240) {
              final ink = await StrokeGlyphPixels.coverage(
                (c, s) => glyph.paint(c, s, _ink, pose),
                _box,
                pixelRatio: 3,
              );
              expect(ink.any((a) => a > 0), isTrue, reason: 'blank at $where');
            } else if (before case final before?) {
              for (var i = 0; i < strokes.length; i++) {
                final (was, now) = (before[i], strokes[i]);
                switch ((glyph.isDot(was), glyph.isDot(now))) {
                  case (false, true):
                    expect(
                      _length(was),
                      lessThan(glyph.weight),
                      reason: 'stroke $i vanished long, before $where',
                    );
                  case (true, false):
                    expect(
                      _length(now),
                      lessThan(glyph.weight),
                      reason: 'stroke $i appeared long at $where',
                    );
                  case _:
                }
              }
            }
            before = strokes;
          });
        }
      });

      test('$name: the script settles on the settled pose', () async {
        final controller = family.controller(script.first);
        addTearDown(controller.dispose);
        for (final state in script.skip(1)) {
          family.go(controller, state);
          _run(controller, done: () => _settledAt(controller, state));
        }
        final last = script.last;
        expect(controller.value.to, last);
        final settled = family.settled(last, controller.value.spin);
        final actual = await StrokeGlyphPixels.coverage(
          (c, s) => family.glyph.paint(c, s, _ink, controller.value),
          _box,
          pixelRatio: 3,
        );
        final ideal = await StrokeGlyphPixels.coverage(
          (c, s) => family.glyph.paint(c, s, _ink, settled),
          _box,
          pixelRatio: 3,
        );
        expect(actual, ideal);
      });
    }

    test('a translucent glyph covers its crossings once', () async {
      // Drawn as one path, the X's crossing is no darker than its arms.
      const grey = Color(0x80000000);
      final coverage = await StrokeGlyphPixels.coverage(
        (c, s) => _close.paint(
          c,
          s,
          grey,
          const ChromeMorphGlyphPose(ChromeCloseGlyphState.close),
        ),
        _box,
        pixelRatio: 3,
      );
      final most = coverage.reduce(math.max);
      expect(most, lessThanOrEqualTo(0x81));
    });
  });

  group('widget', () {
    Widget host(
      Widget child, {
      ChromeMotionSpeed? speed,
      bool ticking = true,
    }) => Directionality(
      textDirection: TextDirection.ltr,
      child: ChromeMotionScope(
        speed: speed,
        child: TickerMode(
          enabled: ticking,
          child: Center(child: child),
        ),
      ),
    );

    testWidgets('morphs to a new state and then stops ticking', (tester) async {
      await tester.pumpWidget(
        host(
          const AnimatedChromeGlyph(
            glyph: _back,
            state: ChromeBackGlyphState.back,
          ),
        ),
      );
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(
        host(
          const AnimatedChromeGlyph(
            glyph: _back,
            state: ChromeBackGlyphState.close,
          ),
        ),
      );
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a spinner ticks while shown and stops when hidden', (
      tester,
    ) async {
      const busy = AnimatedChromeGlyph(
        glyph: _close,
        state: ChromeCloseGlyphState.progress,
      );
      await tester.pumpWidget(host(busy));
      await tester.pump(_frame);
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpWidget(host(busy, ticking: false));
      await tester.pump(_frame);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(host(busy));
      expect(tester.binding.hasScheduledFrame, isTrue);
      // Asked for the X, it finishes its cycle and stops.
      await tester.pumpWidget(
        host(
          const AnimatedChromeGlyph(
            glyph: _close,
            state: ChromeCloseGlyphState.close,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(_frame);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('under instant speed nothing ticks', (tester) async {
      await tester.pumpWidget(
        host(
          const AnimatedChromeGlyph(
            glyph: _search,
            state: ChromeSearchGlyphState.progress,
          ),
          speed: ChromeMotionSpeed.instant,
        ),
      );
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('paints and takes no input', (tester) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        host(
          GestureDetector(
            onTap: () => taps++,
            child: const AnimatedChromeGlyph(
              glyph: _menu,
              state: ChromeMenuGlyphState.menu,
              size: 40,
              semanticLabel: 'Menu',
            ),
          ),
        ),
      );
      final glyph = find.byType(AnimatedChromeGlyph<ChromeMenuGlyphState>);
      expect(tester.getSize(glyph), const Size.square(40));
      expect(
        find.descendant(of: glyph, matching: find.byType(Listener)),
        findsNothing,
      );
      expect(find.bySemanticsLabel('Menu'), findsOneWidget);
      await tester.tapAt(
        tester.getCenter(glyph),
        kind: PointerDeviceKind.touch,
      );
      expect(taps, 1);
      semantics.dispose();
    });

    testWidgets('a glyph that points back mirrors right to left', (
      tester,
    ) async {
      final key = GlobalKey();
      Future<List<int>> coverage(TextDirection direction) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: direction,
            child: Center(
              child: RepaintBoundary(
                key: key,
                child: const AnimatedChromeGlyph(
                  glyph: _back,
                  state: ChromeBackGlyphState.back,
                ),
              ),
            ),
          ),
        );
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        return (await tester.runAsync(() async {
          final image = await boundary.toImage();
          final alpha = await StrokeGlyphPixels.coverageOfImage(image);
          image.dispose();
          return alpha;
        }))!;
      }

      final ltr = await coverage(TextDirection.ltr);
      final rtl = await coverage(TextDirection.rtl);
      int at(List<int> c, int x, int y) => c[y * 24 + x];
      // The tip: at the left left to right, at the right right to left.
      expect(at(ltr, 3, 12), greaterThan(0));
      expect(at(rtl, 3, 12), 0);
      expect(at(rtl, 20, 12), greaterThan(0));
      expect(at(ltr, 20, 12), 0);
    });
  });
}
