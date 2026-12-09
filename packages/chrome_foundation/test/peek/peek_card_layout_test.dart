/// The card peek's placement: the card's margins with and without a menu,
/// the menu at the start edge, a shorter card centred, the pull arrow.
///
/// **Seam:** `PeekCardLayout.place`, pure.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const window = Size(400, 800);
  const padding = EdgeInsets.only(top: 24, bottom: 16);

  test('with a menu, the card runs from the top inset to 10 above the menu, '
      'which stands 38 above the bottom inset at the start edge', () {
    final layout = PeekCardLayout.place(
      window: window,
      padding: padding,
      menu: const Size(200, 120),
    );
    expect(layout.menu, const Rect.fromLTWH(8, 800 - 16 - 38 - 120, 200, 120));
    expect(layout.card, Rect.fromLTRB(8, 24, 392, layout.menu!.top - 10));
    expect(layout.arrow, isNull);
  });

  test('right to left, the menu stands at the right edge', () {
    final layout = PeekCardLayout.place(
      window: window,
      padding: padding,
      menu: const Size(200, 120),
      direction: TextDirection.rtl,
    );
    expect(layout.menu!.right, 392);
  });

  test('with none, the card is inset 24 from both insets, the arrow 12 '
      'above it', () {
    final layout = PeekCardLayout.place(window: window, padding: padding);
    expect(layout.card, const Rect.fromLTRB(8, 48, 392, 800 - 16 - 24));
    expect(layout.arrow, const Rect.fromLTWH(200 - 16, 48 - 12 - 16, 32, 16));
  });

  test('a preferred height centres a shorter card', () {
    final layout = PeekCardLayout.place(
      window: window,
      padding: padding,
      preferredHeight: 200,
    );
    expect(layout.card.height, 200);
    const room = (800 - 16 - 24) - 24;
    expect(layout.card.top, 24 + (room - 200) / 2);
  });
}
