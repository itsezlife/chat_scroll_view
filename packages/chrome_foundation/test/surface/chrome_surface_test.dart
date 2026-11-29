/// The surface layer: every route page's text root lays the host's layer
/// over its page once, and a surface's bar reports how far up it reaches.
///
/// **Seam:** [ChromeSurfaceLayer] above a navigator, [ChromeTextRoot] and
/// [ChromeSurfaceBar] in pushed pages.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<ChromeSurface> built;
  late BuildContext home;

  Future<void> pumpApp(WidgetTester tester, {bool layer = true}) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    built = [];
    Widget app = WidgetsApp(
      color: const Color(0xFF000000),
      // A root above the navigator, as a host puts one: no route, no
      // surface.
      builder: (context, child) => ChromeTextRoot(child: child!),
      pageRouteBuilder: <T>(settings, builder) =>
          PageRouteBuilder<T>(pageBuilder: (context, _, _) => builder(context)),
      home: Builder(
        builder: (context) {
          home = context;
          return const SizedBox.expand();
        },
      ),
    );
    if (layer) {
      app = ChromeSurfaceLayer(
        builder: (context, surface, child) {
          built.add(surface);
          return KeyedSubtree(key: ValueKey(surface), child: child);
        },
        child: app,
      );
    }
    await tester.pumpWidget(
      ChromeThemeScope(palette: const ChromePalette.dark(), child: app),
    );
  }

  Route<void> page(Widget child) => PageRouteBuilder<void>(
    pageBuilder: (context, _, _) => ChromeTextRoot(child: child),
  );

  testWidgets('a pushed page gets the layer once for its route; the root '
      'above the navigator and a root nested in the page get none', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(built, isEmpty);

    Navigator.of(
      home,
    ).push(page(const ChromeTextRoot(child: SizedBox.expand()))).ignore();
    await tester.pumpAndSettle();
    expect(built.map((s) => s.route).toSet(), hasLength(1));
    final surface = built.last;
    expect(surface.route?.isCurrent, isTrue);
    expect(surface.bars.value, EdgeInsets.zero);
  });

  testWidgets('an overlay entry gets a surface only from an overlay root, '
      'once, which says when it starts to close', (tester) async {
    await pumpApp(tester);
    final closing = ValueNotifier(false);
    addTearDown(closing.dispose);
    final overlay = Overlay.of(home, rootOverlay: true);
    // A popup's ordinary text root outside a route makes none.
    final plain = OverlayEntry(
      builder: (_) => const ChromeTextRoot(child: SizedBox.expand()),
    );
    overlay.insert(plain);
    await tester.pump();
    expect(built, isEmpty);

    final entry = OverlayEntry(
      builder: (_) => ChromeSurfaceRoot.overlay(
        closing: closing,
        child: const ChromeTextRoot(child: SizedBox.expand()),
      ),
    );
    overlay.insert(entry);
    await tester.pump();
    expect(built.toSet(), hasLength(1));
    final surface = built.last;
    expect(surface.route, isNull);
    expect(surface.closing.value, isFalse);

    closing.value = true;
    expect(surface.closing.value, isTrue);

    entry
      ..remove()
      ..dispose();
    plain
      ..remove()
      ..dispose();
    await tester.pump();
  });

  testWidgets('no layer, no surface', (tester) async {
    await pumpApp(tester, layer: false);
    late BuildContext inner;
    Navigator.of(home)
        .push(
          page(
            Builder(
              builder: (context) {
                inner = context;
                return const SizedBox.expand();
              },
            ),
          ),
        )
        .ignore();
    await tester.pumpAndSettle();
    expect(ChromeSurface.maybeOf(inner), isNull);
  });

  testWidgets("a surface's bar reports the distance from the screen's bottom "
      'to its top, and nothing once it goes', (tester) async {
    await pumpApp(tester);
    final showBar = ValueNotifier(true);
    addTearDown(showBar.dispose);
    Navigator.of(home)
        .push(
          page(
            ValueListenableBuilder<bool>(
              valueListenable: showBar,
              builder: (context, shows, _) => Stack(
                children: [
                  if (shows)
                    const Positioned(
                      left: 0,
                      right: 0,
                      bottom: 30,
                      height: 90,
                      child: ChromeSurfaceBar(child: SizedBox.expand()),
                    ),
                ],
              ),
            ),
          ),
        )
        .ignore();
    await tester.pumpAndSettle();
    final surface = built.last;
    expect(surface.bars.value.bottom, 120);

    showBar.value = false;
    await tester.pumpAndSettle();
    expect(surface.bars.value.bottom, 0);
  });
}
