/// The field of a recording's words, frame by frame: how a word comes in, how
/// the field grows, scrolls, comes and goes. The values are worked out by hand
/// from the formulas of the reference.
///
/// **Seam:** `RecordFieldMotion`.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

const _spec = RecordTranscriptSpec();
const _listens = RecordTranscript(
  words: SpokenText(),
  note: RecordTranscriptNote.listening(),
  isListening: true,
);
const _stands = RecordTranscript(words: SpokenText(), canSend: true);

Matcher _near(double value) => moreOrLessEquals(value, epsilon: 0.001);

/// A field that is in and listens, one line of 20 in it.
RecordFieldMotion _field([RecordTranscript transcript = _listens]) {
  final field = RecordFieldMotion(_spec)..measure(line: 20, words: 20);
  _run(field, 2, transcript);
  return field;
}

void _run(
  RecordFieldMotion field,
  double seconds, [
  RecordTranscript? transcript = _listens,
]) {
  for (var at = 0; at < (seconds * 100).round(); at++) {
    field.advance(0.01, transcript);
  }
}

List<(String, double)> _fadesOf(RecordFieldMotion field) => [
  for (final fade in field.fades)
    (field.text.substring(fade.start, fade.end), fade.from),
];

void main() {
  group('a word', () {
    test('comes in over 360 ms and keeps the button\'s colour for a fifth of '
        'its 1.5 s', () {
      final field = _field()..setText('one');
      final begun = field.now;
      for (final (at, alpha, settled) in [
        (0.0, 0.0, 0.0),
        (0.18, 0.875, 0.0),
        (0.36, 1.0, 0.007),
        (0.9, 1.0, 0.5),
        (1.5, 1.0, 1.0),
      ]) {
        field.advance(begun + at - field.now, _listens);
        final look = field.lookOf(field.fades.single);
        expect(look.alpha, _near(alpha), reason: 'alpha at $at');
        expect(look.settled, _near(settled), reason: 'colour at $at');
      }
    });

    test('of several each comes 40 ms after the one before, the seventh with '
        'the sixth', () {
      final field = _field()..setText('a b c d e f g');
      expect([
        for (final fade in field.fades) fade.at - field.now,
      ], [0.0, 0.04, 0.08, 0.12, 0.16, 0.2, 0.2].map(_near).toList());
    });

    // What was there, what is there now, which words come in and from what.
    for (final (what, old, next, fades, change) in [
      (
        'after others: the last one takes the colour again',
        'one two',
        'one two three',
        [('two', 1.0), (' three', 0.0)],
        RecordTextChange.continued,
      ),
      (
        'longer than it was heard',
        'one tw',
        'one two',
        [('two', 1.0)],
        RecordTextChange.continued,
      ),
      (
        'another one, with one after it',
        'one too',
        'one two three',
        [('two', 0.8), (' three', 0.0)],
        RecordTextChange.continued,
      ),
      (
        'in the middle: those after it are heard anew too',
        'one too three',
        'one two three',
        [('two', 0.8), (' three', 0.8)],
        RecordTextChange.continued,
      ),
      (
        'that only takes a capital',
        'one two',
        'One two',
        [('One', 0.8), (' two', 0.8)],
        RecordTextChange.continued,
      ),
      (
        'of another text',
        'one two',
        'eins zwei',
        <(String, double)>[],
        RecordTextChange.replaced,
      ),
      (
        'taken back',
        'one two',
        '',
        <(String, double)>[],
        RecordTextChange.replaced,
      ),
    ]) {
      test(what, () {
        final field = _field()..setText(old);
        _run(field, 2);
        expect(field.setText(next), change);
        expect(_fadesOf(field), fades);
      });
    }

    test('that is there never goes while it is heard anew', () {
      final field = _field()..setText('one too');
      _run(field, 2);
      field.setText('one two');
      for (var i = 0; i < 200; i++) {
        expect(field.lookOf(field.fades.last).alpha, greaterThanOrEqualTo(0.8));
        field.advance(0.01, _listens);
      }
    });

    test('that still comes in goes on when more are said', () {
      final field = _field()..setText('one');
      _run(field, 0.18);
      field.setText('one two');
      expect(field.fades, hasLength(2));
      expect(field.lookOf(field.fades.first).alpha, _near(0.875));
      expect(field.lookOf(field.fades.last).alpha, 0);
    });
  });

  test(
    'another text comes once the old one is gone, a half of 220 ms each',
    () {
      final field = _field()..setText('one');
      _run(field, 2);
      field.setText('eins');
      for (final (step, old, next) in [
        (0.0, 1.0, 0.0),
        (0.055, 0.5, 0.0),
        (0.055, 0.0, 0.0),
        (0.055, 0.0, 0.5),
        (0.055, 0.0, 1.0),
      ]) {
        field.advance(step, _listens);
        expect(field.oldText, _near(old));
        expect(field.newText, _near(next));
      }
    },
  );

  group('the height', () {
    test('is there at once the first time', () {
      final field = RecordFieldMotion(_spec)..measure(line: 20, words: 60);
      // (44 - 20) / 2 above and under three lines.
      expect(field.height, _near(84));
    });

    test('a new line is taken once it held for 34 ms, then over 320 ms', () {
      final field = _field();
      expect(field.height, _near(44));
      field
        ..measure(line: 20, words: 40)
        ..advance(0.01, _listens);
      field.advance(0.03, _listens);
      expect(field.height, _near(44));
      field.advance(0.01, _listens);
      expect(field.height, _near(44));
      field.advance(0.16, _listens);
      // 1 - (1 - .5)^3 of the 20 more.
      expect(field.height, moreOrLessEquals(61.5, epsilon: 0.01));
      field.advance(0.16, _listens);
      expect(field.height, _near(64));
    });

    test('a text that wraps anew and back moves nothing', () {
      final field = _field()
        ..measure(line: 20, words: 40)
        ..advance(0.016, _listens)
        ..measure(line: 20, words: 20);
      for (var i = 0; i < 40; i++) {
        field.advance(0.016, _listens);
        expect(field.height, 44);
      }
    });

    test('ends at six lines, and the words go up under the seventh', () {
      final field = _field()..measure(line: 20, words: 200);
      _run(field, 3);
      expect(field.height, _near(144));
      expect(field.scrollEnd, 80);
      expect(field.scroll, _near(80));
      expect(field.wordsTop, _near(12 - 80));
      expect(field.fadeAbove, 1);
      expect(field.fadeBelow, 0);
    });
  });

  group('the scroll', () {
    RecordFieldMotion long() {
      final field = _field()..measure(line: 20, words: 200);
      _run(field, 3);
      return field;
    }

    test('follows a new line, two thirds of the way in 120 ms', () {
      final field = long()..measure(line: 20, words: 220);
      _run(field, 0.12);
      expect(field.scroll, _near(80 + 20 * 0.63212));
    });

    test('stays where a finger put it while more is said, and follows again '
        'from the end', () {
      final field = long()
        ..scrollBy(-50, isDragging: true)
        ..endScroll();
      field.measure(line: 20, words: 240);
      _run(field, 1);
      expect(field.scroll, _near(30));
      expect(field.fadeBelow, 1);
      field
        ..scrollBy(200, isDragging: true)
        ..endScroll();
      field.measure(line: 20, words: 260);
      _run(field, 2);
      expect(field.scroll, _near(140));
    });

    test('a short text does not scroll', () {
      final field = _field()..scrollBy(-30);
      expect(field.scroll, 0);
    });
  });

  group('the field', () {
    test('comes from 10 under its place over 300 ms', () {
      final field = RecordFieldMotion(_spec)
        ..measure(line: 20, words: 20)
        ..advance(0.05, _listens)
        ..advance(0.05, _listens)
        ..advance(0.05, _listens);
      expect(field.alpha, _near(0.5));
      expect(field.drop, _near(5));
      expect(field.scaleX, _near(0.97));
      expect(field.scaleY, _near(0.97));
    });

    test('goes by folding down over 260 ms, faster gone than small', () {
      final field = _field();
      for (var i = 0; i < 13; i++) {
        field.advance(0.01, null);
      }
      expect(field.alpha, _near(0.25));
      expect(field.drop, 0);
      expect(field.scaleX, _near(0.96));
      expect(field.scaleY, _near(0.675));
      _run(field, 0.2, null);
      expect(field.isGone, isTrue);
      expect(field.moves, isFalse);
      expect(field.text, isEmpty);
    });

    test('its light follows a louder voice sooner than a quieter', () {
      final field = _field();
      for (var i = 0; i < 12; i++) {
        field.advance(0.01, _listens, level: 1);
      }
      expect(field.level, _near(0.63212));
      for (var i = 0; i < 40; i++) {
        field.advance(0.01, _listens);
      }
      expect(field.level, _near(0.63212 * 0.36788));
    });

    test('the button that sends comes with the pause and the words', () {
      final field = _field();
      expect(field.send, 0);
      _run(field, 0.16, _stands);
      expect(field.standing, _near(0.5));
      expect(field.send, _near(0.5));
      expect(field.sendScale, _near(0.8));
    });

    test('the caret turns in 1.06 s and is there only while it listens', () {
      final field = RecordFieldMotion(_spec)..measure(line: 20, words: 20);
      _run(field, 1.06 * 3);
      expect(field.caret, _near(1));
      field.advance(0.53, _listens);
      expect(field.caret, lessThan(0.01));
      _run(field, 2, _stands);
      expect(field.caret, _near(0));
    });

    test('a motion that is off puts everything in its place', () {
      final field = RecordFieldMotion(_spec)
        ..measure(line: 20, words: 20)
        ..setText('one two')
        ..measure(line: 20, words: 40)
        ..settle(_stands);
      expect(field.alpha, 1);
      expect(field.height, 64);
      expect(field.fades, isEmpty);
      expect(field.send, 1);
      expect(field.moves, isFalse);
      field.settle(null);
      expect(field.isGone, isTrue);
    });
  });

  group('an action', () {
    const withSettings = RecordTranscript(
      words: SpokenText(),
      isListening: true,
      actions: [RecordTranscriptAction.settings],
    );
    const withSend = RecordTranscript(
      words: SpokenText(),
      isListening: true,
      actions: [
        RecordTranscriptAction.settings,
        RecordTranscriptAction.sendText,
      ],
    );

    test('comes two thirds of the way in 100 ms from 6 under its place', () {
      final field = _field();
      _run(field, 0.1, withSettings);
      final look = field.actionLook(RecordTranscriptAction.settings);
      const share = 0.63212, eased = share * share * (3 - 2 * share);
      expect(look.alpha, _near(share));
      expect(look.drop, _near(6 * (1 - eased)));
      expect(look.scale, _near(0.9 + 0.1 * eased));
    });

    test('one that goes is there until it is gone', () {
      final field = _field();
      _run(field, 1, withSend);
      expect(field.actions, withSend.actions);
      _run(field, 0.06, withSettings);
      expect(field.actions, withSend.actions);
      expect(field.shareOf(RecordTranscriptAction.sendText), _near(0.36788));
      _run(field, 1, withSettings);
      expect(field.actions, withSettings.actions);
    });

    test('the name of the language takes its new width by itself', () {
      final field = _field()..measureLabel(80);
      expect(field.labelWidth, 80);
      field.measureLabel(40);
      _run(field, 0.11);
      expect(field.labelWidth, _near(40 + 40 * 0.36788));
    });
  });
}
