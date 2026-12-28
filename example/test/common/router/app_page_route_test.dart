import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A page of the app over another: a drag from its middle closes it on a
/// phone, and moves nothing with a mouse's platforms.
void main() {
  final page = find.byKey(const ValueKey<String>('page'));
  final below = find.byKey(const ValueKey<String>('below'));

  Future<void> open(WidgetTester tester, {bool canPop = true}) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: MaterialApp(
          navigatorKey: navigator,
          home: const SizedBox.expand(key: ValueKey('below')),
        ),
      ),
    );
    navigator.currentState!
        .push(
          AppPageRoute<void>(
            builder: (_) => PopScope(
              canPop: canPop,
              child: const Scaffold(key: ValueKey('page')),
            ),
          ),
        )
        .ignore();
    await tester.pumpAndSettle();
    expect(page, findsOneWidget);
    expect(below, findsNothing, reason: 'covered');
  }

  Future<TestGesture> pull(WidgetTester tester, double by) async {
    final gesture = await tester.startGesture(const Offset(300, 300));
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(Offset(by / 20, 0));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pump(const Duration(milliseconds: 200));
    return gesture;
  }

  const touch = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  testWidgets('the page below shows under the drag, and stays when it ends '
      'past half the width', (tester) async {
    await open(tester);
    final gesture = await pull(tester, 480);
    expect(below, findsOneWidget);
    expect(tester.getTopLeft(page).dx, greaterThan(300));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(page, findsNothing);
    expect(below, findsOneWidget);
  }, variant: touch);

  testWidgets('a short slow drag settles back', (tester) async {
    await open(tester);
    await (await pull(tester, 120)).up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(page), Offset.zero);
  }, variant: touch);

  testWidgets('a drag the other way moves nothing', (tester) async {
    await open(tester);
    final gesture = await pull(tester, -280);
    expect(tester.getTopLeft(page), Offset.zero);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(page, findsOneWidget);
  }, variant: touch);

  testWidgets('a page that takes its back for itself still leaves by the '
      'drag', (tester) async {
    await open(tester, canPop: false);
    await (await pull(tester, 480)).up();
    await tester.pumpAndSettle();
    expect(page, findsNothing);
  }, variant: touch);

  testWidgets('on a desktop a drag moves nothing', (tester) async {
    await open(tester);
    final gesture = await pull(tester, 480);
    expect(tester.getTopLeft(page), Offset.zero);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(page, findsOneWidget);
  }, variant: TargetPlatformVariant.desktop());
}
