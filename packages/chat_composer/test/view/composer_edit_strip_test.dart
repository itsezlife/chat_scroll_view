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
import 'package:flutter/gestures.dart';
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

  group('the bar', () {
    const picture = ValueKey('picture');
    const veil = ValueKey('veil');
    ComposerHeader bar({
      bool edits = true,
      ComposerEditBarStyle style = ComposerEditBarStyle.$Desktop,
    }) => ComposerHeader.edit(
      preview: 'a caption that is long enough to be cut at the end of the bar',
      style: style,
      timeLeft: const Duration(minutes: 2),
      onDismiss: () => log.add('dismiss'),
      onOpen: () => log.add('open'),
      onMenu: (position) => log.add('menu'),
      media: ComposerEditMedia(
        label: 'Edit photo',
        builder: (context) => const SizedBox(key: picture),
        veil: (context) => const SizedBox(key: veil),
        onEdit: edits ? () => log.add('edit') : null,
      ),
    );

    double opacityOver(WidgetTester tester, Finder finder) => tester
        .widget<Opacity>(
          find.ancestor(of: finder, matching: find.byType(Opacity)).first,
        )
        .opacity;
    final pencil = find.descendant(
      of: find.byType(Opacity),
      matching: find.byType(ChromeIcon),
    );
    Future<TestGesture> hover(WidgetTester tester, Finder at) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(at));
      await tester.pump();
      return mouse;
    }

    testWidgets(
      'a press on the picture edits, elsewhere it opens the message',
      (tester) async {
        await _show(tester, bar());
        expectChromeText(tester, within: find.byType(ComposerHeaderStrip));
        expect(tester.getSize(find.byType(ComposerHeaderStrip)).height, 49);
        expect(tester.getSize(find.byKey(picture)), const Size.square(32));
        await tester.tapAt(tester.getCenter(find.byKey(picture)));
        await tester.pump(ComposerHeaderStrip.tapGuard);
        await tester.tapAt(
          tester.getTopLeft(find.byType(ComposerHeaderStrip)) +
              const Offset(8, 24),
        );
        await tester.pump(ComposerHeaderStrip.tapGuard);
        await tester.tap(find.textContaining('a caption'));
        await tester.pump(ComposerHeaderStrip.tapGuard);
        expect(log, ['edit', 'open', 'open']);
      },
    );

    testWidgets('a picture that cannot be edited is part of the bar', (
      tester,
    ) async {
      await _show(tester, bar(edits: false));
      await hover(tester, find.byKey(picture));
      await tester.pumpAndSettle();
      expect(pencil, findsNothing);
      await tester.tapAt(tester.getCenter(find.byKey(picture)));
      await tester.pump(ComposerHeaderStrip.tapGuard);
      expect(log, ['open']);
    });

    testWidgets('a burst over all of it does one thing', (tester) async {
      await _show(tester, bar());
      final at = tester.getCenter(find.byKey(picture));
      for (var i = 0; i < 4; i++) {
        await tester.tapAt(at);
        await tester.tapAt(at, buttons: kSecondaryButton);
        await tester.tap(find.byType(ComposerButton));
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(log, ['edit']);
      await tester.pump(ComposerHeaderStrip.tapGuard);
    });

    testWidgets('a secondary click opens the menu wherever it lands', (
      tester,
    ) async {
      await _show(tester, bar());
      for (final at in [
        tester.getCenter(find.byKey(picture)),
        tester.getCenter(find.textContaining('a caption')),
      ]) {
        await tester.tapAt(at, buttons: kSecondaryButton);
        await tester.pump(ComposerHeaderStrip.tapGuard);
      }
      expect(log, ['menu', 'menu']);
    });

    testWidgets('under the pointer the veil gives way to the pencil, and turns '
        'back from where it is', (tester) async {
      await _show(tester, bar());
      expect(opacityOver(tester, pencil), 0);
      expect(opacityOver(tester, find.byKey(veil)), 1);
      final mouse = await hover(tester, find.byKey(picture));
      await tester.pump(const Duration(milliseconds: 80));
      expect(opacityOver(tester, pencil), closeTo(0.5, 0.01));
      expect(opacityOver(tester, find.byKey(veil)), closeTo(0.5, 0.01));
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(opacityOver(tester, pencil), closeTo(0.5, 0.01));
      await tester.pumpAndSettle();
      expect(opacityOver(tester, pencil), 0);
    });

    testWidgets('with less motion the pencil is there at once', (tester) async {
      await tester.pumpWidget(
        composerHarness(
          ComposerHeaderStrip(header: bar()),
          motionSpeed: ChromeMotionSpeed.instant,
        ),
      );
      await hover(tester, find.byKey(picture));
      await tester.pump();
      expect(opacityOver(tester, pencil), 1);
    });

    testWidgets('fits a narrow window in both directions, mirrored', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          composerHarness(
            SizedBox(width: 280, child: ComposerHeaderStrip(header: bar())),
            textDirection: direction,
          ),
        );
        expect(tester.takeException(), isNull);
        final strip = tester.getRect(find.byType(ComposerHeaderStrip));
        final at = tester.getRect(find.byKey(picture));
        expect(
          direction == TextDirection.ltr
              ? at.left - strip.left
              : strip.right - at.right,
          53,
        );
      }
    });

    testWidgets('lies as its style says', (tester) async {
      await _show(
        tester,
        bar(
          style: ComposerEditBarStyle.$Desktop.copyWith(
            height: 60,
            preview: 40,
          ),
        ),
      );
      expect(tester.getSize(find.byType(ComposerHeaderStrip)).height, 60);
      expect(tester.getSize(find.byKey(picture)), const Size.square(40));
    });

    test('is a desktop form: none on phones and on the web', () {
      const desktops = {
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
      };
      for (final platform in TargetPlatform.values) {
        expect(
          ComposerEditBarStyle.forPlatform(platform),
          desktops.contains(platform) ? ComposerEditBarStyle.$Desktop : null,
        );
        expect(ComposerEditBarStyle.forPlatform(platform, isWeb: true), isNull);
      }
    });
  });
}
