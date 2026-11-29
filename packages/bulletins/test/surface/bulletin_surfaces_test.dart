/// The surface stack and each surface's own slot: feedback with a context
/// lands on that context's surface, feedback without one on the topmost
/// live surface, above its bars; a surface that closes takes its notice.
///
/// **Seams:** [BulletinSurfaces] as plain Dart; [BulletinHost] on a home
/// route and [BulletinSurface] in pushed routes under a
/// [BulletinSurfacesScope].
library;

import 'package:bulletins/bulletins.dart';
import 'package:bulletins/testing.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('stack', () {
    late List<BulletinController> controllers;

    setUp(() => controllers = []);
    tearDown(() {
      for (final controller in controllers) {
        controller.dispose();
      }
    });

    BulletinController slot() {
      final controller = BulletinController(
        policy: const BulletinPolicy.android(),
        clock: ManualBulletinClock(),
      );
      controllers.add(controller);
      return controller;
    }

    test('shows on the topmost live surface, and on the one below once it '
        'leaves; nowhere with none', () {
      final stack = BulletinSurfaces();
      expect(stack.show(const Bulletin(message: 'lost')), isNull);

      final screen = slot();
      final sheet = slot();
      stack.register(screen, owner: 'screen');
      final onSheet = stack.register(sheet, owner: 'sheet')!;
      stack.show(const Bulletin(message: 'one'));
      expect(sheet.current.value?.bulletin.message, 'one');
      expect(screen.current.value, isNull);

      onSheet.remove();
      expect(onSheet.isLive, isFalse);
      stack.show(const Bulletin(message: 'two'));
      expect(screen.current.value?.bulletin.message, 'two');
    });

    test('leave takes the surface of an owner off at once, and its notice '
        'with it as surfaceGone; the next notice goes below', () {
      final stack = BulletinSurfaces();
      final screen = slot();
      final menu = slot();
      stack
        ..register(screen, owner: 'screen')
        ..register(menu, owner: 'menu');
      final shown = stack.show(const Bulletin(message: 'on the menu'))!;

      stack
        ..leave('menu')
        ..leave('menu')
        ..leave('nobody');

      expect(stack.controllerOf('menu'), isNull);
      expect(shown.closed, completion(BulletinExit.surfaceGone));
      expect(menu.current.value, isNull);
      stack.show(const Bulletin(message: 'after'));
      expect(screen.current.value?.bulletin.message, 'after');
    });

    test('one surface per owner: a second slot there is not registered', () {
      final stack = BulletinSurfaces();
      final first = slot();
      expect(stack.register(first, owner: 'route'), isNotNull);
      expect(stack.register(slot(), owner: 'route'), isNull);
      expect(stack.controllerOf('route'), same(first));
      expect(stack.register(slot()..dispose()), isNull);
    });
  });

  group('routes', () {
    late BulletinSurfaces stack;
    late BulletinController screen;
    late BuildContext home;

    Future<void> pumpApp(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      stack = BulletinSurfaces();
      screen = BulletinController(policy: const BulletinPolicy.android());
      addTearDown(screen.dispose);
      await tester.pumpWidget(
        ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(
            strings: ChromeStringsPresets.english,
            child: BulletinSurfacesScope(
              surfaces: stack,
              child: WidgetsApp(
                color: const Color(0xFF000000),
                pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
                  pageBuilder: (context, _, _) => builder(context),
                ),
                home: BulletinHost(
                  controller: screen,
                  announce: (_, _) {},
                  child: Builder(
                    builder: (context) {
                      home = context;
                      return const SizedBox.expand();
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // A surface over the screen: an opaque page with a bar 100 high at its
    // bottom, whose own bulletins keep clear of it.
    Future<BuildContext> pushSurface(
      WidgetTester tester, {
      Duration reverse = Duration.zero,
    }) async {
      late BuildContext page;
      final bars = ValueNotifier(const EdgeInsets.only(bottom: 100));
      addTearDown(bars.dispose);
      Navigator.of(home)
          .push(
            PageRouteBuilder<void>(
              reverseTransitionDuration: reverse,
              pageBuilder: (context, _, _) => BulletinSurface(
                bars: bars,
                policy: const BulletinPolicy.android(),
                announce: (_, _) {},
                child: Builder(
                  builder: (context) {
                    page = context;
                    return const ColoredBox(
                      color: Color(0xFF101010),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: SizedBox(
                          key: ValueKey('bar'),
                          height: 100,
                          width: double.infinity,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          )
          .ignore();
      await tester.pumpAndSettle();
      return page;
    }

    Future<void> frames(WidgetTester tester) async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    testWidgets('without a context a bulletin shows on the pushed surface, '
        'drawn over it above its bar; the screen gets none', (tester) async {
      await pumpApp(tester);
      await pushSurface(tester);

      stack.show(const Bulletin(message: 'denied'));
      await frames(tester);

      expect(screen.current.value, isNull);
      expect(find.text('denied').hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(find.text('denied')).dy,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byKey(const ValueKey('bar'))).dy,
        ),
      );
    });

    testWidgets("with a context a bulletin shows on that context's surface", (
      tester,
    ) async {
      await pumpApp(tester);
      final page = await pushSurface(tester);

      BulletinScope.of(page).show(const Bulletin(message: 'saved'));
      await frames(tester);
      expect(screen.current.value, isNull);
      expect(find.text('saved').hitTestable(), findsOneWidget);
      expect(BulletinScope.of(home), same(screen));
    });

    testWidgets('a surface that closes takes its notice; it does not move to '
        'the screen, which gets what is raised after', (tester) async {
      await pumpApp(tester);
      final page = await pushSurface(
        tester,
        reverse: const Duration(milliseconds: 300),
      );
      final handle = stack.show(const Bulletin(message: 'on top'))!;
      await frames(tester);

      Navigator.of(page).pop();
      await tester.pump();
      expect(handle.exit, BulletinExit.surfaceGone);
      // While it goes, what its page raises shows on the screen.
      BulletinScope.of(page).show(const Bulletin(message: 'after'));
      expect(screen.current.value?.bulletin.message, 'after');
      await tester.pumpAndSettle();
      expect(find.text('on top'), findsNothing);
    });

    testWidgets('an overlay entry with its own surface takes the notices '
        'raised while it is up; as it starts to close it takes its notice, '
        'and what it raises then goes to the screen', (tester) async {
      await pumpApp(tester);
      final closing = ValueNotifier(false);
      addTearDown(closing.dispose);
      late BuildContext popup;
      final entry = OverlayEntry(
        builder: (_) => BulletinSurface(
          closing: closing,
          policy: const BulletinPolicy.android(),
          announce: (_, _) {},
          child: Builder(
            builder: (context) {
              popup = context;
              return const ColoredBox(color: Color(0xFF101010));
            },
          ),
        ),
      );
      Overlay.of(home, rootOverlay: true).insert(entry);
      addTearDown(() {
        entry
          ..remove()
          ..dispose();
      });
      await frames(tester);

      final handle = stack.show(const Bulletin(message: 'on the popup'))!;
      await frames(tester);
      expect(screen.current.value, isNull);
      expect(find.text('on the popup').hitTestable(), findsOneWidget);

      closing.value = true;
      expect(handle.exit, BulletinExit.surfaceGone);
      BulletinScope.of(popup).show(const Bulletin(message: 'chosen'));
      expect(screen.current.value?.bulletin.message, 'chosen');
    });
  });
}
