/// The keyboard across surfaces: a surface opened over a focused field
/// closes its keyboard, and closing the surface gives nothing back, unless a
/// route hands the keyboard over or a panel standing in the keyboard's place
/// holds the field's focus.
///
/// **Seams:** [SurfaceKeyboardObserver] on the navigator, for every route a
/// host or a package pushes; the package's own opens
/// ([ChromeSheetRoute.show], [ChromeBoxLayer.open]) on a navigator without
/// it; [SurfaceKeyboard.holdFocus] for a keyboard-replacing panel.
library;

import 'dart:async';

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A host page with one field, its keyboard raised, under a navigator.
final class _Host {
  final focus = FocusNode(debugLabel: 'host field');
  late BuildContext context;

  Future<void> pump(
    WidgetTester tester, {
    List<NavigatorObserver> observers = const [],
  }) async {
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: observers,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.light(),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              this.context = context;
              return Center(child: TextField(focusNode: focus));
            },
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  }

  NavigatorState get navigator => Navigator.of(context);
}

/// Each kind of surface a host opens, as its push over the host's context.
final Map<String, Future<void> Function(BuildContext host)> _kinds = {
  'a page': (host) => Navigator.of(host).push(
    MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('page'))),
  ),
  'a viewer (a page route with no transition)': (host) =>
      Navigator.of(host).push(
        PageRouteBuilder<void>(
          opaque: false,
          pageBuilder: (_, _, _) => const ColoredBox(color: Colors.black),
        ),
      ),
  'a dialog': (host) => showDialog<void>(
    context: host,
    builder: (_) => const AlertDialog(content: Text('dialog')),
  ),
  'a standard bottom sheet': (host) => showModalBottomSheet<void>(
    context: host,
    builder: (_) => const SizedBox(height: 200, child: Text('sheet')),
  ),
  'a menu route': (host) => showMenu<void>(
    context: host,
    position: const RelativeRect.fromLTRB(10, 10, 10, 10),
    items: const [PopupMenuItem(child: Text('item'))],
  ),
};

void _expectNothingBack(WidgetTester tester, _Host host) {
  expect(host.focus.hasFocus, isFalse, reason: 'the field got focus back');
  expect(
    tester.testTextInput.isVisible,
    isFalse,
    reason: 'the keyboard came back',
  );
}

void main() {
  group('with the observer on the navigator', () {
    for (final MapEntry(key: kind, value: open) in _kinds.entries) {
      testWidgets('$kind closes the keyboard and closing it brings nothing '
          'back', (tester) async {
        final host = _Host();
        await host.pump(tester, observers: [SurfaceKeyboardObserver()]);

        unawaited(open(host.context));
        await tester.pumpAndSettle();
        _expectNothingBack(tester, host);

        host.navigator.pop();
        await tester.pumpAndSettle();
        _expectNothingBack(tester, host);
      });
    }

    testWidgets('a route the host says hands the keyboard over keeps the '
        "field's focus for its own hand-over", (tester) async {
      final host = _Host();
      await host.pump(
        tester,
        observers: [
          SurfaceKeyboardObserver(
            keepsKeyboard: (route) => route.settings.name == 'panel',
          ),
        ],
      );

      var focusedAtOpen = false;
      unawaited(
        host.navigator.push(
          PageRouteBuilder<void>(
            settings: const RouteSettings(name: 'panel'),
            opaque: false,
            pageBuilder: (_, _, _) {
              focusedAtOpen = host.focus.hasFocus;
              return const SizedBox.expand();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(focusedAtOpen, isTrue);
    });

    testWidgets('a held focus (a panel in the keyboard\'s place) stays with '
        'the field across a surface, and a released hold no longer holds', (
      tester,
    ) async {
      final host = _Host();
      await host.pump(tester, observers: [SurfaceKeyboardObserver()]);
      var panelUp = true;
      final hold = SurfaceKeyboard.holdFocus(() => panelUp);
      addTearDown(hold.release);

      // The sheet's scope takes focus while it is up; the field's is the
      // panel's to keep, so it comes back when the sheet goes.
      unawaited(_kinds['a standard bottom sheet']!(host.context));
      await tester.pumpAndSettle();
      host.navigator.pop();
      await tester.pumpAndSettle();
      expect(host.focus.hasFocus, isTrue);

      panelUp = false;
      unawaited(_kinds['a dialog']!(host.context));
      await tester.pumpAndSettle();
      host.navigator.pop();
      await tester.pumpAndSettle();
      _expectNothingBack(tester, host);

      host.focus.requestFocus();
      await tester.pumpAndSettle();
      panelUp = true;
      hold.release();
      unawaited(_kinds['a dialog']!(host.context));
      await tester.pumpAndSettle();
      host.navigator.pop();
      await tester.pumpAndSettle();
      expect(host.focus.hasFocus, isFalse);
    });

    testWidgets("a surface with its own field raises its keyboard; the host's "
        'field does not get it back on close', (tester) async {
      final host = _Host();
      await host.pump(tester, observers: [SurfaceKeyboardObserver()]);
      final search = FocusNode(debugLabel: 'search');
      addTearDown(search.dispose);

      unawaited(
        host.navigator.push(
          MaterialPageRoute<void>(
            builder: (_) =>
                Scaffold(body: TextField(focusNode: search, autofocus: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(search.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      host.navigator.pop();
      await tester.pumpAndSettle();
      _expectNothingBack(tester, host);
    });
  });

  group("the package's own opens, on a navigator without the observer", () {
    testWidgets('a chrome sheet', (tester) async {
      final host = _Host();
      await host.pump(tester);

      unawaited(
        ChromeSheetRoute.show<void>(
          host.context,
          opening: const ChromeSheetOpening.slide(
            open: Duration(milliseconds: 200),
            close: Duration(milliseconds: 200),
          ),
          builder: (_) => const SizedBox(height: 200),
        ),
      );
      await tester.pumpAndSettle();
      _expectNothingBack(tester, host);

      host.navigator.pop();
      await tester.pumpAndSettle();
      _expectNothingBack(tester, host);
    });

    testWidgets('a box layer', (tester) async {
      final host = _Host();
      await host.pump(tester);

      unawaited(
        ChromeBoxLayer.open<void>(
          host.context,
          barrierColor: const Color(0x7F000000),
          transitionDuration: const Duration(milliseconds: 200),
          builder: (_) => const SizedBox(width: 200, height: 100),
        ),
      );
      await tester.pumpAndSettle();
      _expectNothingBack(tester, host);

      host.navigator.pop();
      await tester.pumpAndSettle();
      _expectNothingBack(tester, host);
    });

    testWidgets('a box layer under a held focus leaves it', (tester) async {
      final host = _Host();
      await host.pump(tester);
      final hold = SurfaceKeyboard.holdFocus(() => true);
      addTearDown(hold.release);

      unawaited(
        ChromeBoxLayer.open<void>(
          host.context,
          barrierColor: const Color(0x7F000000),
          transitionDuration: const Duration(milliseconds: 200),
          requestFocus: false,
          builder: (_) => const SizedBox(width: 200, height: 100),
        ),
      );
      await tester.pumpAndSettle();
      expect(host.focus.hasFocus, isTrue);
      host.navigator.pop();
      await tester.pumpAndSettle();
    });
  });

  group('a page whose keys are heard by a scope of its own', () {
    Future<(BuildContext, List<LogicalKeyboardKey>)> pump(
      WidgetTester tester,
    ) async {
      final keys = <LogicalKeyboardKey>[];
      late BuildContext page;
      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: [SurfaceKeyboardObserver()],
          builder: (context, child) => ChromeThemeScope(
            palette: const ChromePalette.light(),
            child: child!,
          ),
          home: FocusScope(
            autofocus: true,
            onKeyEvent: (_, event) {
              if (event case KeyDownEvent(:final logicalKey)) {
                keys.add(logicalKey);
              }
              return KeyEventResult.handled;
            },
            child: Builder(
              builder: (context) {
                page = context;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (page, keys);
    }

    for (final MapEntry(key: kind, value: open) in {
      ..._kinds,
      'a box layer': (BuildContext host) => ChromeBoxLayer.open<void>(
        host,
        barrierColor: const Color(0x7F000000),
        transitionDuration: const Duration(milliseconds: 200),
        builder: (_) => const SizedBox(width: 200, height: 100),
      ),
    }.entries) {
      testWidgets('hears them again after $kind', (tester) async {
        final (page, keys) = await pump(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        expect(keys, [LogicalKeyboardKey.keyA]);

        unawaited(open(page));
        await tester.pumpAndSettle();
        Navigator.of(page).pop();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
        expect(keys, [LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyB]);
      });
    }

    testWidgets('hears them again after a chrome menu', (tester) async {
      final (page, keys) = await pump(tester);
      final menu = ChromeMenu.show(
        page,
        anchor: const Rect.fromLTWH(100, 100, 40, 40),
        look: const ChromeMenuLook.classic(),
        entries: [
          ChromeMenuEntry.action(id: 'one', label: 'One', onSelected: () {}),
        ],
      );
      await tester.pumpAndSettle();
      menu.close();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      expect(keys, [LogicalKeyboardKey.keyB]);
    });

    testWidgets('leaves the focus where the chosen row put it', (tester) async {
      final (page, keys) = await pump(tester);
      final field = FocusNode();
      addTearDown(field.dispose);
      final menu = ChromeMenu.show(
        page,
        anchor: const Rect.fromLTWH(100, 100, 40, 40),
        look: const ChromeMenuLook.classic(),
        entries: [
          ChromeMenuEntry.action(
            id: 'one',
            label: 'One',
            onSelected: () => unawaited(
              Navigator.of(page).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    body: TextField(focusNode: field, autofocus: true),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
      await tester.pumpAndSettle();
      // The menu measures a double tap in real time.
      await tester.runAsync(
        () => Future<void>.delayed(ChromeMenu.doubleTapWindow),
      );
      await tester.tap(find.text('One'));
      await tester.pumpAndSettle();
      expect(menu.isOpen, isFalse);
      expect(field.hasPrimaryFocus, isTrue);
      expect(keys, isEmpty);
    });
  });
}
