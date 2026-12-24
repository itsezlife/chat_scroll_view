/// The edit header strip: its lines, its buttons in their place, the time left
/// and the one input guard over all of them.
///
/// **Seam:** `ComposerHeaderStrip` over a `ComposerHeader.edit`, under the
/// composer's scopes.
library;

import 'package:chat_composer/chat_composer.dart';
import 'package:chat_composer/src/view/composer_button.dart';
import 'package:chat_composer/src/view/composer_header_strip.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/composer_harness.dart';

Future<void> _show(WidgetTester tester, ComposerHeader header) =>
    tester.pumpWidget(composerHarness(ComposerHeaderStrip(header: header)));

void main() {
  late List<String> log;
  setUp(() => log = []);

  ComposerHeader withButtons() => ComposerHeader.edit(
    preview: 'a caption',
    onDismiss: () => log.add('dismiss'),
    actions: [
      ComposerHeaderAction(
        icon: ChromeIconId.edit,
        label: 'Edit photo',
        onTap: () => log.add('edit'),
      ),
      ComposerHeaderAction(
        icon: ChromeIconId.image,
        label: 'Replace photo',
        onTap: () => log.add('replace'),
      ),
    ],
  );

  testWidgets('without a tap of its own the strip is its two lines', (
    tester,
  ) async {
    await _show(tester, const ComposerHeader.edit(preview: 'a caption'));
    expect(find.text('a caption'), findsOneWidget);
    expect(find.byType(ChromeInk), findsNothing);
    expectChromeText(tester, within: find.byType(ComposerHeaderStrip));
  });

  testWidgets('the buttons take the place of the lines, with the press '
      'feedback', (tester) async {
    await _show(tester, withButtons());
    expect(find.text('a caption'), findsNothing);
    for (final label in ['Edit photo', 'Replace photo']) {
      expect(
        find.ancestor(of: find.text(label), matching: find.byType(ChromeInk)),
        findsOneWidget,
      );
    }
    expectChromeText(tester, within: find.byType(ComposerHeaderStrip));
  });

  testWidgets('a burst over the lines, the buttons and the cross does one '
      'thing', (tester) async {
    await _show(tester, withButtons());
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Replace photo'));
      await tester.tap(find.text('Edit photo'));
      await tester.tap(find.byType(ComposerButton));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(log, ['replace']);

    await tester.pump(ComposerHeaderStrip.tapGuard);
    await tester.tap(find.byType(ComposerButton));
    expect(log, ['replace', 'dismiss']);
    await tester.pump(ComposerHeaderStrip.tapGuard);

    log.clear();
    await _show(
      tester,
      ComposerHeader.edit(preview: 'Add media', onOpen: () => log.add('open')),
    );
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Add media'));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(log, ['open']);
    await tester.pump(ComposerHeaderStrip.tapGuard);
  });

  testWidgets('the time left stands on the strip', (tester) async {
    await _show(
      tester,
      const ComposerHeader.edit(
        preview: 'a',
        timeLeft: Duration(minutes: 4, seconds: 9),
      ),
    );
    expect(find.text('4:09'), findsOneWidget);
  });

  testWidgets('long labels fit a narrow strip in both directions', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        composerHarness(
          Directionality(
            textDirection: direction,
            child: Center(
              child: SizedBox(
                width: 280,
                child: ComposerHeaderStrip(header: withButtons()),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
