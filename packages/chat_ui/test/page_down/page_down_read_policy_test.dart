import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const range = PageDownViewport$Fake.rangeOf;

  // The band is 600 tall. The rows on screen → the row they read up to before
  // any scroll, and after one.
  final table = <(String, ChatVisibleRange, int?, int?)>[
    ('all rows wholly in view', range(1, 12), 12, 12),
    ('three quarters of the last row', range(1, 12, lastShown: .75), 12, 12),
    ('less of it', range(1, 12, lastShown: .74), 12, 11),
    ('a fifth of it', range(1, 12, lastShown: .2), 12, 11),
    ('a sliver of it', range(1, 12, lastShown: .19), 11, 11),
    ('a last row that fills the band', range(1, 12, lastHeight: 800), 12, 12),
    (
      'one that fills half of it',
      range(1, 12, lastHeight: 800, lastShown: .5),
      11,
      11,
    ),
    (
      'a last row over a quarter of the band, cut',
      range(1, 12, lastHeight: 200, lastShown: .7),
      11,
      11,
    ),
    ('a tall row above the last', range(1, 12, filled: true), 12, 12),
    ('one row alone, all the band', range(11, 11, height: 800), 11, 11),
    (
      'one row alone, a sliver',
      range(11, 11, height: 800, lastShown: .1),
      null,
      null,
    ),
  ];
  for (final (name, rows, open, scrolled) in table) {
    test('$name: ${open ?? 'none'}, scrolled ${scrolled ?? 'none'}', () {
      const policy = PageDownReadPolicy();
      expect(policy.readUpTo(rows, scrolling: false), open);
      expect(policy.readUpTo(rows, scrolling: true), scrolled);
    });
  }

  test('the host says how much of a row is enough', () {
    const policy = PageDownReadPolicy(visibilityThreshold: .1);
    for (final scrolling in [false, true]) {
      expect(
        policy.readUpTo(range(1, 12, lastShown: .1), scrolling: scrolling),
        12,
      );
      expect(
        policy.readUpTo(range(1, 12, lastShown: .09), scrolling: scrolling),
        11,
      );
    }
  });
}
