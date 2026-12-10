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
  }) => tester.pumpWidget(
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

    expect(
      tester.getRect(find.byType(ChromeBox)).bottom,
      lessThanOrEqualTo(500),
    );
  });
}
