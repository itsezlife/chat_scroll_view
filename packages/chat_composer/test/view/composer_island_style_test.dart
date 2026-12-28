/// An island of a host's own measures, and the host's widget at its end.
///
/// **Seam:** [ComposerView] with a [ComposerIslandStyle], observed through
/// the island's rect, its text and where the trailing widget stands.
library;

import 'package:chat_composer/chat_composer.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:composer_editable/composer_editable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/composer_harness.dart';

void main() {
  const island = ComposerIslandStyle(
    height: 40,
    radius: 20,
    sideGap: 16,
    fontSize: 17,
    topPad: 9,
    bottomPad: 9.75,
    maxLines: 4,
  );
  const trailing = ValueKey('trailing');

  Future<ComposerController> mount(
    WidgetTester tester, {
    ComposerIslandStyle island = const ComposerIslandStyle(),
    Widget? trailing,
  }) async {
    final composer = ComposerController();
    addTearDown(composer.dispose);
    await tester.pumpWidget(
      composerHarness(
        ComposerView(
          controller: composer,
          spec: ComposerSpec(),
          safeAreaBottom: 0,
          maxWidth: 1000,
          island: island,
          trailing: trailing,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return composer;
  }

  Rect glass(WidgetTester tester) =>
      tester.getRect(find.byType(GlassSurface).first);

  testWidgets('one line stands at its height, its sides at its gap', (
    tester,
  ) async {
    await mount(tester, island: island);
    final view = tester.getRect(find.byType(ComposerView));
    expect(glass(tester).height, 40);
    expect(glass(tester).left - view.left, 16);
    expect(view.right - glass(tester).right, 16);
  });

  testWidgets('it grows to its most lines, then scrolls', (tester) async {
    final composer = await mount(tester, island: island);
    composer.text.text = 'a\nb\nc\nd';
    await tester.pumpAndSettle();
    final four = glass(tester).height;
    // Four lines of 17 x 1.25 and the pads.
    expect(four, closeTo(4 * 21.25 + 18.75, 2));
    composer.text.text = 'a\nb\nc\nd\ne\nf';
    await tester.pumpAndSettle();
    expect(glass(tester).height, four);
  });

  testWidgets("the host's trailing widget stands inside, at the end of the "
      'bottom line, the text before it', (tester) async {
    final composer = await mount(
      tester,
      trailing: const SizedBox(key: trailing, width: 54, height: 44),
    );
    composer.text.text = 'a\nb\nc';
    await tester.pumpAndSettle();
    final end = tester.getRect(find.byKey(trailing));
    expect(glass(tester).right - end.right, 2);
    expect(glass(tester).bottom - end.bottom, closeTo(0, 0.01));
    expect(
      tester.getRect(find.byType(ExtendedEditableText)).right,
      lessThanOrEqualTo(end.left),
    );
  });
}
