import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The chrome's box: the palette's surface around its child, on a layer
/// that keeps it above the keyboard.
void main() {
  const palette = ChromePalette.light();

  Future<void> pumpHost(
    WidgetTester tester, {
    EdgeInsets insets = EdgeInsets.zero,
  }) {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (c, _, _) => builder(c),
        ),
        builder: (context, navigator) => MediaQuery(
          data: MediaQueryData(size: const Size(400, 800), viewInsets: insets),
          child: ChromeThemeScope(
            palette: palette,
            child: ChromeStringsScope(
              strings: ChromeStringsPresets.english,
              child: navigator!,
            ),
          ),
        ),
        home: const SizedBox.expand(),
      ),
    );
  }

  BuildContext hostOf(WidgetTester tester) =>
      tester.element(find.byType(SizedBox).first);

  testWidgets('paints the palette surface, rounded, at its own width', (
    tester,
  ) async {
    await pumpHost(tester);
    ChromeAlert.open<void>(
      hostOf(tester),
      builder: (context) => const ChromeBox(
        width: 300,
        child: SizedBox(height: 50, child: Text('field')),
      ),
    ).ignore();
    await tester.pumpAndSettle();

    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(ChromeBox),
        matching: find.byType(DecoratedBox),
      ),
    );
    final decoration = box.decoration as BoxDecoration;
    expect(decoration.color, palette.surface);
    expect(decoration.borderRadius, BorderRadius.circular(12));
    expect(tester.getSize(find.byType(ChromeBox)).width, 300);
    expectChromeText(tester, within: find.byType(ChromeBox));
  });

  testWidgets('a box on a layer rises above the keyboard', (tester) async {
    await pumpHost(tester, insets: const EdgeInsets.only(bottom: 300));
    ChromeAlert.open<void>(
      hostOf(tester),
      builder: (context) => const ChromeBox(
        maxWidth: 300,
        child: SizedBox(height: 50, child: Text('field')),
      ),
    ).ignore();
    await tester.pumpAndSettle();

    // In the middle of what the keyboard leaves.
    expect(tester.getCenter(find.byType(ChromeBox)).dy, 250);
  });

  testWidgets('an alert rises by the keyboard once', (tester) async {
    await pumpHost(tester, insets: const EdgeInsets.only(bottom: 300));
    ChromeAlert.show(
      hostOf(tester),
      title: 'Delete?',
      confirm: 'Delete',
      cancel: 'Cancel',
    ).ignore();
    await tester.pumpAndSettle();

    expect(tester.getCenter(find.byType(ChromeAlert)).dy, 250);
  });

  testWidgets('the layer keeps the keyboard to itself: a box that makes room '
      'for one, and a box shown over it, rise once', (tester) async {
    await pumpHost(tester, insets: const EdgeInsets.only(bottom: 300));
    late BuildContext box;
    Widget page(String text) => ChromeSheetRoot(
      child: Builder(
        builder: (context) {
          box = context;
          return SizedBox(height: 50, child: Text(text));
        },
      ),
    );
    ChromeBoxLayer.open<void>(
      hostOf(tester),
      barrierColor: const Color(0x80000000),
      transitionDuration: const Duration(milliseconds: 200),
      builder: (_) => page('first'),
    ).ignore();
    await tester.pumpAndSettle();
    expect(MediaQuery.viewInsetsOf(box), EdgeInsets.zero);
    expect(
      tester
          .getCenter(
            find
                .ancestor(
                  of: find.text('first'),
                  matching: find.byType(SizedBox),
                )
                .first,
          )
          .dy,
      250,
    );

    ChromeBoxLayer.of(box).show<void>((_) => page('second')).ignore();
    await tester.pumpAndSettle();
    expect(
      tester
          .getCenter(
            find
                .ancestor(
                  of: find.text('second'),
                  matching: find.byType(SizedBox),
                )
                .first,
          )
          .dy,
      250,
    );
  });
}
