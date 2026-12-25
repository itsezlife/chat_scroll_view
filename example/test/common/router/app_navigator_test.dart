import 'dart:async';

import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/common/router/app_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opening and leaving pages through [AppNavigator]: a page opens one thing
/// at a time and leaves once, however fast it is tapped.
void main() {
  final pushed = <String?>[];
  setUp(pushed.clear);

  Route<void> page(String name, {bool canPop = true}) => AppPageRoute<void>(
    settings: RouteSettings(name: name),
    builder: (_) => PopScope(canPop: canPop, child: _Page(name)),
  );

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    ChromeThemeScope(
      palette: const ChromePalette.dark(),
      child: MaterialApp(
        navigatorObservers: [_Pushes(pushed)],
        home: const _Page('home'),
      ),
    ),
  );

  BuildContext at(WidgetTester tester, String name) =>
      tester.element(find.text(name, skipOffstage: false));

  testWidgets('two opens in one frame push one page, whatever they open', (
    tester,
  ) async {
    await pump(tester);
    unawaited(AppNavigator.push(at(tester, 'home'), page('a')));
    unawaited(AppNavigator.push(at(tester, 'home'), page('b')));
    unawaited(
      AppSheet.show<void>(
        at(tester, 'home'),
        builder: (_) => const Text('sheet'),
      ),
    );
    await tester.pumpAndSettle();

    expect(pushed, ['a']);
    expect(find.text('a'), findsOneWidget);
    expect(find.text('sheet'), findsNothing);
  });

  testWidgets('a dropped push answers null at once', (tester) async {
    await pump(tester);
    unawaited(AppNavigator.push(at(tester, 'home'), page('a')));
    var answered = false;
    unawaited(
      AppNavigator.push(
        at(tester, 'home'),
        page('b'),
      ).then((_) => answered = true),
    );
    await tester.pump();
    expect(answered, isTrue);
  });

  testWidgets('the opened page opens its own; back on the first, it opens '
      'again', (tester) async {
    await pump(tester);
    unawaited(AppNavigator.push(at(tester, 'home'), page('a')));
    await tester.pumpAndSettle();
    unawaited(AppNavigator.push(at(tester, 'a'), page('b')));
    await tester.pumpAndSettle();
    expect(pushed, ['a', 'b']);

    unawaited(AppNavigator.back(at(tester, 'b')));
    await tester.pumpAndSettle();
    unawaited(AppNavigator.back(at(tester, 'a')));
    await tester.pumpAndSettle();
    unawaited(AppNavigator.push(at(tester, 'home'), page('c')));
    await tester.pumpAndSettle();
    expect(pushed, ['a', 'b', 'c']);
    expect(find.text('c'), findsOneWidget);
  });

  testWidgets('a page taken away without an answer frees its opener', (
    tester,
  ) async {
    await pump(tester);
    final route = page('a');
    unawaited(AppNavigator.push(at(tester, 'home'), route));
    await tester.pumpAndSettle();
    Navigator.of(at(tester, 'home')).removeRoute(route);
    await tester.pumpAndSettle();

    unawaited(AppNavigator.push(at(tester, 'home'), page('b')));
    await tester.pumpAndSettle();
    expect(find.text('b'), findsOneWidget);
  });

  testWidgets('a surface whose show fails frees the page, its error the '
      "caller's", (tester) async {
    await pump(tester);
    await expectLater(
      AppNavigator.open<void>(
        at(tester, 'home'),
        () async => throw StateError('no surface'),
      ),
      throwsStateError,
    );
    unawaited(AppNavigator.push(at(tester, 'home'), page('a')));
    await tester.pumpAndSettle();
    expect(pushed, ['a']);
  });

  testWidgets('a burst of backs leaves one page, and the leaving page opens '
      'nothing', (tester) async {
    await pump(tester);
    unawaited(AppNavigator.push(at(tester, 'home'), page('a')));
    await tester.pumpAndSettle();
    unawaited(AppNavigator.push(at(tester, 'a'), page('b')));
    await tester.pumpAndSettle();

    final leaving = at(tester, 'b');
    unawaited(AppNavigator.back(leaving));
    unawaited(AppNavigator.back(leaving));
    await tester.pump(const Duration(milliseconds: 20));
    unawaited(AppNavigator.back(leaving));
    unawaited(AppNavigator.push(leaving, page('c')));
    await tester.pumpAndSettle();

    expect(pushed, ['a', 'b']);
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsNothing);
  });

  testWidgets('a back a page keeps for itself leaves it as it was: the next '
      'back and open go through', (tester) async {
    await pump(tester);
    unawaited(AppNavigator.push(at(tester, 'home'), page('a', canPop: false)));
    await tester.pumpAndSettle();
    unawaited(AppNavigator.back(at(tester, 'a')));
    await tester.pumpAndSettle();
    expect(find.text('a'), findsOneWidget);

    unawaited(AppNavigator.push(at(tester, 'a'), page('b')));
    await tester.pumpAndSettle();
    expect(find.text('b'), findsOneWidget);
  });

  testWidgets('a surface the app raises by itself shows over whatever is '
      'open', (tester) async {
    await pump(tester);
    final navigator = Navigator.of(at(tester, 'home'));
    unawaited(AppNavigator.push(at(tester, 'home'), page('a')));
    unawaited(AppNavigator.raise(navigator, page('b')));
    await tester.pumpAndSettle();
    expect(pushed, ['a', 'b']);
  });

  testWidgets('opening a page does not rebuild the one it opens from', (
    tester,
  ) async {
    var builds = 0;
    late BuildContext home;
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              builds++;
              home = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    unawaited(AppNavigator.push(home, page('a')));
    await tester.pumpAndSettle();
    unawaited(AppNavigator.back(at(tester, 'a')));
    await tester.pumpAndSettle();
    expect(builds, 1);
  });
}

class _Page extends StatelessWidget {
  const _Page(this.name);

  final String name;

  @override
  Widget build(BuildContext context) =>
      Material(child: Center(child: Text(name)));
}

final class _Pushes extends NavigatorObserver {
  _Pushes(this.names);

  final List<String?> names;

  @override
  void didPush(Route<Object?> route, Route<Object?>? previousRoute) {
    if (previousRoute != null) names.add(route.settings.name);
  }
}
