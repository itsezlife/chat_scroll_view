import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// The band of these tests is 600 tall: up to 150 a row is short, from 600
/// it fills the band.
ChatVisibleRow _row(int id, double shown, double height) =>
    (id: id, visibleFraction: shown, height: height);

void main() {
  const policy = PageDownReadPolicy();
  const range = PageDownViewport$Fake.rangeOf;

  // The rows on screen of a chat read up to 10 × its newest message → the
  // row the open reads up to next, null for none.
  group('at the open', () {
    final table = <(String, ChatVisibleRange, int, int?)>[
      ('nothing unread in view', range(1, 10), 30, null),
      ('one short row, in view', range(1, 11), 12, 11),
      (
        'one short last row, a fifth of it',
        range(1, 11, lastShown: .2),
        11,
        11,
      ),
      ('one short last row, less', range(1, 11, lastShown: .19), 11, null),
      ('one medium last row, wholly', range(1, 11, lastHeight: 200), 11, 11),
      (
        'one medium last row, nearly',
        range(1, 11, lastHeight: 200, lastShown: .99),
        11,
        null,
      ),
      ('one row that fills the band', range(1, 11, lastHeight: 800), 11, null),
      ('two short rows', range(1, 12, next: _row(11, 1, 60)), 12, 12),
      (
        'two rows, the first medium and cut: neither',
        range(1, 12, next: _row(11, .8, 200)),
        12,
        null,
      ),
      (
        'a short row, then a tall one: the short one',
        range(1, 12, lastHeight: 800, next: _row(11, 1, 80)),
        12,
        11,
      ),
      ('two short rows, the first not measured', range(1, 12), 12, null),
      ('five short rows', range(1, 15), 15, 15),
      ('five, the last cut to a fifth', range(1, 15, lastShown: .2), 15, 15),
      (
        'five, the last medium and cut',
        range(1, 15, lastHeight: 200, lastShown: .8),
        15,
        null,
      ),
      ('five with a tall row among them', range(1, 15, filled: true), 15, null),
      (
        'a backlog, three quarters below',
        range(1, 15, next: _row(11, 1, 60)),
        30,
        null,
      ),
      ('a backlog, less below', range(1, 16), 30, 16),
      ('the first row on screen is the first unread', range(11, 11), 11, 11),
    ];
    for (final (name, rows, newest, read) in table) {
      test('$name: ${read ?? 'none'}', () {
        final candidate = policy.candidate(
          rows,
          baseline: 10,
          newest: newest,
          scrolling: false,
        );
        expect(candidate, read);
        expect(policy.reads(rows, baseline: 10, scrolling: false), isTrue);
      });
    }

    test('with no baseline nothing is read', () {
      expect(
        policy.reads(range(1, 10), baseline: null, scrolling: false),
        isFalse,
      );
    });
  });

  group('scrolling', () {
    test('the last row is read at the threshold, however tall', () {
      for (final height in [60.0, 800.0]) {
        for (final (shown, reads) in [(.74, false), (.75, true), (1.0, true)]) {
          final rows = range(1, 20, lastHeight: height, lastShown: shown);
          expect(
            policy.candidate(rows, baseline: 10, newest: 99, scrolling: true),
            20,
          );
          expect(policy.reads(rows, baseline: 10, scrolling: true), reads);
        }
      }
    });

    test('a row before the baseline is not a candidate', () {
      expect(
        policy.candidate(
          range(1, 10),
          baseline: 10,
          newest: 99,
          scrolling: true,
        ),
        isNull,
      );
    });
  });
}
