import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, double opacity) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topCenter,
        child: ChromeHeaderShadow(opacity: opacity),
      ),
    ),
  );

  List<int> alphas(WidgetTester tester) {
    final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
    final gradient =
        (box.decoration as BoxDecoration).gradient! as LinearGradient;
    return [for (final c in gradient.colors) (c.a * 255).round()];
  }

  testWidgets('three dp tall, the full width, darkest at the top', (
    tester,
  ) async {
    await pump(tester, 1);
    final size = tester.getSize(find.byType(ChromeHeaderShadow));
    expect(size.height, ChromeHeaderShadow.extent);
    expect(size.width, 800);
    expect(alphas(tester), [16, 16, 9, 9, 2, 2]);
  });

  testWidgets('fades with its opacity, and paints nothing at 0', (
    tester,
  ) async {
    await pump(tester, 0.5);
    expect(alphas(tester).first, 8);
    await pump(tester, 0);
    expect(find.byType(DecoratedBox), findsNothing);
    expect(
      tester.getSize(find.byType(ChromeHeaderShadow)).height,
      ChromeHeaderShadow.extent,
    );
  });
}
