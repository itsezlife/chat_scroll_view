import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A page route that holds its open.
class _HeldRoute extends MaterialPageRoute<void> with HeldOpenRoute<void> {
  _HeldRoute({required super.builder});
}

/// A page that says it is ready when [ready] is tapped.
class _Page extends StatelessWidget {
  const _Page(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: () => HeldOpenScope.ready(context),
        child: Text('$name ready'),
      ),
    ),
  );
}

void main() {
  late HeldOpen opens;
  final navigator = GlobalKey<NavigatorState>();

  setUp(() => opens = HeldOpen());
  tearDown(() => opens.dispose());

  Future<void> pumpHome(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigator,
      home: const Scaffold(body: Text('home')),
    ),
  );

  _HeldRoute routeOf(String name) => _HeldRoute(builder: (_) => _Page(name));

  ModalRoute<Object?> routeOfPage(WidgetTester tester, String name) =>
      ModalRoute.of(
        tester.element(find.text('$name ready', skipOffstage: false)),
      )!;

  testWidgets('a held page is built at once but its transition waits', (
    tester,
  ) async {
    await pumpHome(tester);
    expect(opens.push(navigator.currentState!, routeOf('a')), isNotNull);
    expect(opens.phase, HeldOpenPhase.holding);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('a ready', skipOffstage: false), findsOneWidget);
    expect(routeOfPage(tester, 'a').animation!.value, 0);
  });

  testWidgets('ready before the timeout starts the transition then', (
    tester,
  ) async {
    await pumpHome(tester);
    unawaited(opens.push(navigator.currentState!, routeOf('a')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    HeldOpenScope.ready(
      tester.element(find.text('a ready', skipOffstage: false)),
    );
    expect(opens.phase, HeldOpenPhase.opening);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(routeOfPage(tester, 'a').animation!.value, greaterThan(0));

    await tester.pumpAndSettle();
    expect(routeOfPage(tester, 'a').animation!.value, 1);
    expect(opens.phase, HeldOpenPhase.idle);
  });

  testWidgets('the timeout starts the transition without the page', (
    tester,
  ) async {
    await pumpHome(tester);
    unawaited(opens.push(navigator.currentState!, routeOf('a')));
    await tester.pump();
    await tester.pump(HeldOpenPolicy.timeout - const Duration(milliseconds: 1));
    expect(routeOfPage(tester, 'a').animation!.value, 0);

    await tester.pump(const Duration(milliseconds: 1));
    expect(opens.phase, HeldOpenPhase.opening);
    await tester.pump(const Duration(milliseconds: 16));
    expect(routeOfPage(tester, 'a').animation!.value, greaterThan(0));
    await tester.pumpAndSettle();
    expect(opens.phase, HeldOpenPhase.idle);
  });

  testWidgets('a burst of opens pushes once until the transition ends', (
    tester,
  ) async {
    await pumpHome(tester);
    final nav = navigator.currentState!;
    expect(opens.push(nav, routeOf('a')), isNotNull);
    // The same open again and another one, while held and while sliding.
    expect(opens.push(nav, routeOf('a')), isNull);
    expect(opens.push(nav, routeOf('b')), isNull);
    await tester.pump();
    HeldOpenScope.ready(
      tester.element(find.text('a ready', skipOffstage: false)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(opens.push(nav, routeOf('b')), isNull);
    await tester.pumpAndSettle();

    expect(find.text('b ready', skipOffstage: false), findsNothing);
    // Once it has opened, the next open goes through.
    expect(opens.push(nav, routeOf('b')), isNotNull);
    await tester.pump();
    expect(find.text('b ready', skipOffstage: false), findsOneWidget);
  });

  testWidgets('back is refused while held and while sliding in', (
    tester,
  ) async {
    await pumpHome(tester);
    final nav = navigator.currentState!;
    unawaited(opens.push(nav, routeOf('a')));
    await tester.pump();

    expect(await nav.maybePop(), isTrue);
    await tester.pump();
    expect(find.text('a ready', skipOffstage: false), findsOneWidget);

    HeldOpenScope.ready(
      tester.element(find.text('a ready', skipOffstage: false)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await nav.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('a ready'), findsOneWidget);

    // Opened: back pops it.
    await nav.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('a ready'), findsNothing);
    expect(opens.phase, HeldOpenPhase.idle);
  });

  testWidgets('a held page removed before it opens frees the next open', (
    tester,
  ) async {
    await pumpHome(tester);
    final nav = navigator.currentState!;
    final route = routeOf('a');
    unawaited(opens.push(nav, route));
    await tester.pump();

    nav.removeRoute(route);
    await tester.pump();
    expect(opens.phase, HeldOpenPhase.idle);
    expect(opens.push(nav, routeOf('b')), isNotNull);
  });

  testWidgets('a route pushed without the hold opens as any other', (
    tester,
  ) async {
    await pumpHome(tester);
    unawaited(navigator.currentState!.push(routeOf('a')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(routeOfPage(tester, 'a').animation!.value, greaterThan(0));
    // A ready with nothing held is no change.
    HeldOpenScope.ready(
      tester.element(find.text('a ready', skipOffstage: false)),
    );
    expect(opens.phase, HeldOpenPhase.idle);
  });

  testWidgets('a ready outside any held page is no change', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: _Page('root')));
    HeldOpenScope.ready(tester.element(find.text('root ready')));
  });
}
