/// The rolling text: which parts of a changing line stay and which roll,
/// the roll's clock and its queue, where each part is painted at each
/// moment of a roll, and the menu's speed slider rolling on a change.
///
/// **Seam:** `ChromeRollingLine` and `ChromeTextRoll` as plain values on a
/// test ticker; `ChromeRollingText` pumped and its painting recorded, each
/// painted part checked against the motion's formulas worked out here
/// from the parts' measured widths; `ChromeMenuSpeedSlider` read through
/// the frames it schedules.
library;

import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const TextStyle _style = TextStyle(fontSize: 18);

/// A part as the split should cut it: its text, and whether it is kept.
typedef _Part = (String, bool);

void main() {
  group('ChromeRollingSplit', () {
    // (split, from, to, the new text's parts, the old text's parts).
    final table =
        <
          (String, ChromeRollingSplit, String, String, List<_Part>, List<_Part>)
        >[
          // A count by words: a changed run of words is one part.
          (
            'words',
            ChromeRollingSplit.words,
            '1 сообщение',
            '2 сообщения',
            [('2 сообщения', false)],
            [('1 сообщение', false)],
          ),
          (
            'words',
            ChromeRollingSplit.words,
            '5 сообщений',
            '4 сообщения',
            [('4 сообщения', false)],
            [('5 сообщений', false)],
          ),
          (
            'words',
            ChromeRollingSplit.words,
            '4 сообщения',
            '3 сообщения',
            [('3 ', false), ('сообщения', true)],
            [('4 ', false), ('сообщения', true)],
          ),
          (
            'words',
            ChromeRollingSplit.words,
            '1 message',
            '2 messages',
            [('2 messages', false)],
            [('1 message', false)],
          ),
          (
            'words',
            ChromeRollingSplit.words,
            '9 messages',
            '10 messages',
            [('10 ', false), ('messages', true)],
            [('9 ', false), ('messages', true)],
          ),
          // Places from the end: the word between two changed ones stays.
          (
            'words',
            ChromeRollingSplit.words,
            '3 of 12',
            '4 of 13',
            [('4 ', false), ('of ', true), ('13', false)],
            [('3 ', false), ('of ', true), ('12', false)],
          ),
          // A number by characters, matched from the end.
          (
            'characters',
            ChromeRollingSplit.characters,
            '9',
            '10',
            [('1', false), ('0', false)],
            [('9', false)],
          ),
          (
            'characters',
            ChromeRollingSplit.characters,
            '10',
            '9',
            [('9', false)],
            [('1', false), ('0', false)],
          ),
          (
            'characters',
            ChromeRollingSplit.characters,
            '99',
            '100',
            [('1', false), ('00', false)],
            [('99', false)],
          ),
          (
            'characters',
            ChromeRollingSplit.characters,
            '1.5x',
            '2.5x',
            [('2', false), ('.5x', true)],
            [('1', false), ('.5x', true)],
          ),
          (
            'characters',
            ChromeRollingSplit.characters,
            '1.5x',
            '2x',
            [('2', false), ('x', true)],
            [('1.', false), ('5', false), ('x', true)],
          ),
          // In order: kept only while both texts agree from the start.
          (
            'plain',
            ChromeRollingSplit.plain,
            '9',
            '10',
            [('10', false)],
            [('9', false)],
          ),
          (
            'plain',
            ChromeRollingSplit.plain,
            '1.5x',
            '2.5x',
            [('2.5x', false)],
            [('1.5x', false)],
          ),
          (
            'plain',
            ChromeRollingSplit.plain,
            'abc',
            'abd',
            [('ab', true), ('d', false)],
            [('ab', true), ('c', false)],
          ),
          (
            'edges',
            const ChromeRollingSplit(edges: true),
            'hello world',
            'hello there world',
            [('hello ', true), ('there ', false), ('world', true)],
            [('hello ', true), ('world', true)],
          ),
          (
            'whole',
            const ChromeRollingSplit(whole: true, keepPlace: true),
            'ab',
            'ac',
            [('ac', false)],
            [('ab', false)],
          ),
          (
            'by letter',
            const ChromeRollingSplit(byLetter: true),
            '9',
            '10',
            [('1', false), ('0', false)],
            [('9', false)],
          ),
        ];
    for (final (name, split, from, to, now, old) in table) {
      test('$name: "$from" → "$to"', () {
        final line = ChromeRollingLine(
          from: from,
          to: to,
          style: _style,
          split: split,
        );
        addTearDown(line.dispose);
        expect([for (final p in line.parts) (p.text, p.isKept)], now);
        expect([for (final p in line.oldParts) (p.text, p.isKept)], old);
        for (final part in line.parts.where((p) => p.isKept)) {
          expect(line.oldParts[part.opposite].text, part.text);
          expect(
            line.oldParts[part.opposite].opposite,
            line.parts.indexOf(part),
          );
        }
      });
    }

    test('a part keeps the space after its word in its width', () {
      final line = ChromeRollingLine(
        from: '9 messages',
        to: '10 messages',
        style: _style,
        split: ChromeRollingSplit.words,
      );
      addTearDown(line.dispose);
      expect(line.parts[1].offset, _width('10 '));
      expect(line.oldParts[1].offset, _width('9 '));
      expect(line.toWidth, _width('10 messages'));
      expect(line.fromWidth, _width('9 messages'));
    });

    test('a part is cut with an ellipsis at the room left before it', () {
      final line = ChromeRollingLine(
        from: '1 message',
        to: '2 messages',
        style: _style,
        split: ChromeRollingSplit.words,
        maxWidth: 100,
      );
      addTearDown(line.dispose);
      expect(line.toWidth, lessThanOrEqualTo(100));
      expect(line.toWidth, lessThan(_width('2 messages')));
    });
  });

  group('ChromeTextRoll', () {
    testWidgets('rolls to a new text, and a text asked for meanwhile waits '
        'for the roll to end; a later one replaces it', (tester) async {
      final roll = ChromeTextRoll(
        vsync: const TestVSync(),
        text: '1x',
        motion: ChromeRollingMotion.quick,
      );
      addTearDown(roll.dispose);
      expect(roll.value, 1);
      expect(roll.isRolling, isFalse);

      roll.go('1.5x');
      expect((roll.from, roll.to), ('1x', '1.5x'));
      expect(roll.isRolling, isTrue);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 80));
      expect(roll.progress, inExclusiveRange(0, 1));

      roll
        ..go('2x')
        ..go('2.5x')
        // The text the roll goes to: the waiting one stays.
        ..go('1.5x');
      expect(roll.to, '1.5x');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 1));
      expect((roll.from, roll.to), ('1.5x', '2.5x'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(roll.isRolling, isFalse);
      expect(roll.value, 1);
    });

    testWidgets('under restart a new text ends the roll and rolls from its '
        'end', (tester) async {
      final roll = ChromeTextRoll(
        vsync: const TestVSync(),
        text: '1x',
        motion: ChromeRollingMotion.quick,
        restart: true,
      );
      addTearDown(roll.dispose);
      roll.go('1.5x');
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 80));
      roll.go('2x');
      expect((roll.from, roll.to, roll.progress), ('1.5x', '2x', 0.0));
      expect(roll.isRolling, isTrue);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 200));
      expect(roll.isRolling, isFalse);
    });

    testWidgets('a text shown at once drops the roll and the waiting text', (
      tester,
    ) async {
      final roll = ChromeTextRoll(vsync: const TestVSync(), text: 'a');
      addTearDown(roll.dispose);
      roll
        ..go('b')
        ..go('c')
        ..go('d', animated: false);
      expect((roll.from, roll.to, roll.progress), ('d', 'd', 1.0));
      expect(roll.isRolling, isFalse);
      await tester.pump(const Duration(milliseconds: 500));
      expect(roll.to, 'd');
    });

    testWidgets('carries the way the parts travel', (tester) async {
      final roll = ChromeTextRoll(vsync: const TestVSync(), text: 'a');
      addTearDown(roll.dispose);
      roll.go('b', moveDown: false);
      expect(roll.moveDown, isFalse);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 400));
    });

    test('lands at once under instant motion', () {
      final roll = ChromeTextRoll(vsync: const TestVSync(), text: 'a')
        ..go('b', speed: ChromeMotionSpeed.instant);
      addTearDown(roll.dispose);
      expect(roll.isRolling, isFalse);
      expect((roll.from, roll.to, roll.value), ('a', 'b', 1.0));
    });
  });

  group('ChromeRollingText against the motion formulas', () {
    // Each case: the preset, and its texts in turn with the parts each
    // change is cut into (the new text's, then the old text's).
    final cases =
        <
          (
            String,
            ChromeRollingSplit,
            ChromeRollingMotion,
            ChromeRollingAlign,
            String,
            List<(String, List<_Part>, List<_Part>)>,
          )
        >[
          (
            'a count of messages',
            ChromeRollingSplit.words,
            ChromeRollingMotion.standard,
            ChromeRollingAlign.natural,
            '1 сообщение',
            [
              (
                '2 сообщения',
                [('2 сообщения', false)],
                [('1 сообщение', false)],
              ),
              (
                '5 сообщений',
                [('5 сообщений', false)],
                [('2 сообщения', false)],
              ),
              (
                '4 сообщения',
                [('4 сообщения', false)],
                [('5 сообщений', false)],
              ),
              (
                '3 сообщения',
                [('3 ', false), ('сообщения', true)],
                [('4 ', false), ('сообщения', true)],
              ),
              ('1 message', [('1 message', false)], [('3 сообщения', false)]),
              ('2 messages', [('2 messages', false)], [('1 message', false)]),
              (
                '9 messages',
                [('9 ', false), ('messages', true)],
                [('2 ', false), ('messages', true)],
              ),
              (
                '10 messages',
                [('10 ', false), ('messages', true)],
                [('9 ', false), ('messages', true)],
              ),
              (
                '9 messages',
                [('9 ', false), ('messages', true)],
                [('10 ', false), ('messages', true)],
              ),
              (
                '99 messages',
                [('99 ', false), ('messages', true)],
                [('9 ', false), ('messages', true)],
              ),
              (
                '100 messages',
                [('100 ', false), ('messages', true)],
                [('99 ', false), ('messages', true)],
              ),
            ],
          ),
          (
            'a number in a wave',
            ChromeRollingSplit.characters,
            ChromeRollingMotion.quick,
            ChromeRollingAlign.natural,
            '9',
            [
              ('10', [('1', false), ('0', false)], [('9', false)]),
              ('9', [('9', false)], [('1', false), ('0', false)]),
              ('99', [('9', false), ('9', true)], [('9', true)]),
              ('100', [('1', false), ('00', false)], [('99', false)]),
              ('1.5x', [('1', false), ('.5x', false)], [('100', false)]),
              (
                '2.5x',
                [('2', false), ('.5x', true)],
                [('1', false), ('.5x', true)],
              ),
            ],
          ),
          (
            'a value on the right in a wave',
            ChromeRollingSplit.characters,
            ChromeRollingMotion.quick,
            ChromeRollingAlign.right,
            '1.5x',
            [
              (
                '2x',
                [('2', false), ('x', true)],
                [('1.', false), ('5', false), ('x', true)],
              ),
              (
                '2.5x',
                [('2.', false), ('5', false), ('x', true)],
                [('2', false), ('x', true)],
              ),
            ],
          ),
          (
            'a place among results',
            ChromeRollingSplit.words,
            const ChromeRollingMotion(
              MotionSpec(Duration(milliseconds: 280), Curves.easeOutQuint),
              distance: 0.25,
              wave: 1,
            ),
            ChromeRollingAlign.left,
            '1 of 5',
            [
              (
                '2 of 5',
                [('2 ', false), ('of 5', true)],
                [('1 ', false), ('of 5', true)],
              ),
              (
                '10 of 12',
                [('10 ', false), ('of ', true), ('12', false)],
                [('2 ', false), ('of ', true), ('5', false)],
              ),
              (
                '9 of 12',
                [('9 ', false), ('of 12', true)],
                [('10 ', false), ('of 12', true)],
              ),
            ],
          ),
        ];

    for (final (name, split, motion, align, first, steps) in cases) {
      testWidgets('$name: every part where the formulas put it', (
        tester,
      ) async {
        Widget host(String text) => Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: ChromeRollingText(
              text: text,
              style: _style,
              split: split,
              motion: motion,
              align: align,
            ),
          ),
        );
        await tester.pumpWidget(host(first));
        final box = find.byType(ChromeRollingText);
        final duration = motion.spec.duration.inMicroseconds;
        for (final (text, now, old) in steps) {
          await tester.pumpWidget(host(text));
          for (final rawT in const [0.0, 0.25, 0.5, 0.75, 1.0]) {
            if (rawT == 0) {
              // The ticker's first tick fixes the roll's start.
              await tester.pump();
            } else {
              await tester.pump(
                Duration(microseconds: (duration * 0.25).round()),
              );
            }
            final expected = _referenceFrames(
              now: now,
              old: old,
              rawT: rawT,
              motion: motion,
              align: align,
            );
            expect(
              tester.getSize(box).width,
              closeTo(expected.width, 0.5),
              reason: '"$text" at $rawT: width',
            );
            final painted = _paintedParts(tester, box);
            expect(
              painted.length,
              expected.frames.length,
              reason: '"$text" at $rawT: parts painted',
            );
            for (var i = 0; i < painted.length; i++) {
              final (at, alpha) = painted[i];
              final (part, x, y, a) = expected.frames[i];
              final why = '"$text" at $rawT: part "$part"';
              expect(at.dx, closeTo(x, 0.5), reason: '$why x');
              expect(at.dy, closeTo(y, 0.5), reason: '$why y');
              expect(alpha, closeTo(a, 1), reason: '$why alpha');
            }
          }
          // At the full duration the clock shows the end; it stops on the
          // tick after.
          await tester.pump(const Duration(milliseconds: 1));
          expect(tester.binding.hasScheduledFrame, isFalse);
        }
      });
    }

    testWidgets('its label is the text', (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: ChromeRollingText(text: '3 messages', style: _style),
          ),
        ),
      );
      expect(
        tester.getSemantics(find.byType(ChromeRollingText)).label,
        '3 messages',
      );
    });

    test('a text with a Hebrew or Arabic letter reads right to left', () {
      final hebrew = ChromeRollingLine(
        from: '3 הודעות',
        to: '4 הודעות',
        style: _style,
        split: ChromeRollingSplit.words,
      );
      final latin = ChromeRollingLine(
        from: '3 messages',
        to: '4 messages',
        style: _style,
        split: ChromeRollingSplit.words,
      );
      addTearDown(hebrew.dispose);
      addTearDown(latin.dispose);
      expect(hebrew.isRtl, isTrue);
      expect(latin.isRtl, isFalse);
      expect(
        [for (final p in hebrew.parts) (p.text, p.isKept)],
        [('4 ', false), ('הודעות', true)],
      );
    });

    testWidgets('with fadeOverflow what passes the room fades out at its '
        'end', (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 100,
              child: Align(
                alignment: Alignment.topLeft,
                child: ChromeRollingText(
                  text: '1234 messages',
                  style: _style,
                  layoutWidth: 300,
                  fadeOverflow: true,
                ),
              ),
            ),
          ),
        ),
      );
      final box = find.byType(ChromeRollingText);
      expect(tester.getSize(box).width, 100);
      final fades = <Rect>[];
      expect(
        tester.renderObject(box),
        paints..everything((method, arguments) {
          if (method == #drawRect &&
              (arguments[1] as Paint).blendMode == BlendMode.dstOut) {
            fades.add(arguments[0] as Rect);
          }
          return true;
        }),
      );
      expect(fades, hasLength(1));
      expect(fades.single.left, 100 - ChromeRollingLine.fadeWidth);
      expect(fades.single.right, 101);
    });
  });

  group('ChromeMenuSpeedSlider', () {
    Future<void> open(WidgetTester tester, ChromeMotionSpeed speed) async {
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late BuildContext context;
      await tester.pumpWidget(
        ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeMotionScope(
            speed: speed,
            child: MaterialApp(
              home: Builder(
                builder: (c) {
                  context = c;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );
      ChromeMenu.show(
        context,
        anchor: const Rect.fromLTWH(300, 40, 48, 48),
        look: const ChromeMenuLook.classic(),
        entries: [
          ChromeMenuSpeedSlider.entry(
            speed: 1,
            label: 'Speed',
            onChanged: (speed, {required isFinal}) {},
          ),
        ],
      );
      await tester.pumpAndSettle();
    }

    testWidgets('its speed rolls as a tap changes it, and settles', (
      tester,
    ) async {
      await open(tester, ChromeMotionSpeed.normal);
      final slider = find.byType(ChromeMenuSpeedSlider);
      final box = tester.getRect(slider);
      expect(tester.binding.hasScheduledFrame, isFalse);
      // A tap sets the value at once: only the words' roll moves after it.
      await tester.tapAt(
        Offset(
          box.left + box.width * ChromeMenuSpeed.valueOf(2),
          box.center.dy,
        ),
      );
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('under instant motion the speed changes without a roll', (
      tester,
    ) async {
      await open(tester, ChromeMotionSpeed.instant);
      final box = tester.getRect(find.byType(ChromeMenuSpeedSlider));
      await tester.tapAt(
        Offset(
          box.left + box.width * ChromeMenuSpeed.valueOf(2),
          box.center.dy,
        ),
      );
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });
}

TextPainter _painter(String text) => TextPainter(
  text: TextSpan(text: text, style: _style),
  textDirection: TextDirection.ltr,
  maxLines: 1,
)..layout();

double _width(String text) {
  final painter = _painter(text);
  final width = painter.width;
  painter.dispose();
  return width;
}

/// The parts [box] paints, in order: each one's top left corner and the
/// alpha (0 to 255) of the layer it is painted in.
List<(Offset, int)> _paintedParts(WidgetTester tester, Finder box) {
  final painted = <(Offset, int)>[];
  final layers = <int>[];
  var alpha = 255;
  expect(
    tester.renderObject(box),
    paints..everything((method, arguments) {
      switch (method) {
        case #saveLayer:
          layers.add(alpha);
          alpha = (arguments[1] as Paint).color.a == 1
              ? alpha
              : ((arguments[1] as Paint).color.a * 255).round();
        case #save:
          layers.add(alpha);
        case #restore:
          alpha = layers.removeLast();
        case #drawParagraph:
          painted.add((arguments[1] as Offset, alpha));
      }
      return true;
    }),
  );
  return painted;
}

/// Where the motion's formulas put each part at [rawT], the roll's linear
/// progress, worked out from the parts' measured widths: the box's width,
/// and for each part painted (the new text's, then the old text's that
/// go) its text, x, y and alpha (0 to 255).
///
/// A kept part slides from its old offset to its new one over the eased
/// roll and stays opaque. A coming part sits at its new offset, starting
/// `distance` font sizes above and fading in over its own progress; a
/// going part moves as far down from its old offset as it fades out.
/// Under a wave a part's own progress is its share of the roll: a window
/// `wave` font sizes wide of the widest text, starting later the further
/// the part sits from the leading edge, eased. On the right every text
/// keeps to the box's right edge: a kept part by the eased width, the
/// others by their own text's width.
({double width, List<(String, double, double, int)> frames}) _referenceFrames({
  required List<_Part> now,
  required List<_Part> old,
  required double rawT,
  required ChromeRollingMotion motion,
  required ChromeRollingAlign align,
}) {
  final curve = motion.spec.curve;
  final t = rawT >= 1 ? 1.0 : curve.transform(rawT);
  final fontSize = _style.fontSize!;

  List<(String, bool, double, double)> placed(List<_Part> parts) {
    var x = 0.0;
    return [
      for (final (text, kept) in parts)
        () {
          final width = _width(text);
          final at = x;
          x += width;
          return (text, kept, at, width);
        }(),
    ];
  }

  final newParts = placed(now);
  final oldParts = placed(old);
  final newWidth = newParts.fold<double>(0, (w, p) => w + p.$4);
  final oldWidth = oldParts.fold<double>(0, (w, p) => w + p.$4);
  if (t >= 1) {
    return (
      width: newWidth,
      frames: [for (final (text, _, x, _) in newParts) (text, x, 0.0, 255)],
    );
  }
  final width = oldWidth + (newWidth - oldWidth) * t;
  final full = width;
  double shift(double textWidth) =>
      align == ChromeRollingAlign.right ? full - textWidth : 0;
  final total = math.max(oldWidth, newWidth);
  final waveWidth = motion.wave * fontSize;
  double local(double offset, double textWidth) {
    if (motion.wave <= 0) return t;
    final difference = total - textWidth;
    final alignment = align == ChromeRollingAlign.right ? difference : 0.0;
    final distance = offset + alignment;
    final duration = 1 / total * math.min(waveWidth, total);
    final start = distance / total * (1 - duration);
    return curve.transform(((rawT - start) / duration).clamp(0.0, 1.0));
  }

  final move = fontSize * motion.distance;
  final keptOld = [
    for (final p in oldParts)
      if (p.$2) p,
  ];
  var kept = 0;
  final frames = <(String, double, double, int)>[];
  for (final (text, isKept, offset, _) in newParts) {
    if (isKept) {
      final from = keptOld[kept++].$3;
      final x = from + (offset - from) * t + shift(width);
      frames.add((text, x, 0, 255));
      continue;
    }
    final l = local(offset, newWidth);
    final alpha = (255 * l).toInt();
    if (alpha == 0) continue;
    frames.add((text, offset + shift(newWidth), -move * (1 - l), alpha));
  }
  for (final (text, isKept, offset, _) in oldParts) {
    if (isKept) continue;
    final l = local(offset, oldWidth);
    final alpha = (255 * (1 - l)).toInt();
    if (alpha == 0) continue;
    frames.add((text, offset + shift(oldWidth), move * l, alpha));
  }
  // Every part is one font tall here, so the line's height never moves
  // and no part shifts off the shared baseline.
  return (width: width, frames: frames);
}
