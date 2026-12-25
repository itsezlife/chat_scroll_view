/// The app's keyboard across surfaces opened over the chat's composer: every
/// page, viewer, dialog, sheet and menu closes the keyboard as it opens and
/// gives nothing back when it closes; the attach sheet and the message menu
/// keep it for their own rules; a panel in the keyboard's place keeps the
/// composer's focus across them; an edit asks for the keyboard on purpose.
///
/// **Seam:** the app's navigator observer ([AppSurfaceKeyboard.observer])
/// over the chat's input set ([InputRig]); surfaces pushed on its
/// navigator; observed through the composer's focus, the test text input
/// and the panel's state.
library;

import 'dart:async';

import 'package:attach_sheet/attach_sheet.dart' show AttachSheet;
import 'package:chat_composer/chat_composer.dart' show SoftKeyboardMode;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatMessageMenu;
import 'package:chat_scroll_view_example/src/feature/app/controller/app_surface_keyboard.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_presentation/panel_presentation.dart';

import '../../../support/input_harness.dart';
import '../../../support/test_dependencies.dart';

Future<InputRig> _rig(WidgetTester tester) async {
  final dependencies = (await tester.runAsync(createTestDependencies))!;
  addTearDown(dependencies.dispose);
  return InputRig.pump(
    tester,
    dependencies: dependencies,
    policy: const PanelPresentationPolicy$Mobile(),
    navigatorObservers: [AppSurfaceKeyboard.observer()],
  );
}

NavigatorState _navigator(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first);

/// The composer focused, its keyboard up.
Future<void> _type(WidgetTester tester, InputRig rig) async {
  rig.set.composer.requestFocus();
  await tester.pump();
  rig.set.composer.requestKeyboard();
  rig.keyboard.rest(300);
  await rig.settle(tester);
  expect(rig.set.composer.hasFocus, isTrue);
}

void _expectNothingBack(WidgetTester tester, InputRig rig) {
  expect(rig.set.composer.hasFocus, isFalse, reason: 'focus came back');
  expect(tester.testTextInput.isVisible, isFalse, reason: 'keyboard came back');
}

/// The kinds of surface the app opens over the chat, each as its push.
final Map<String, Future<void> Function(BuildContext context)> _kinds = {
  'a page (settings, logs, debug panels)': (context) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
  'the media viewer (a page route over the chat)': (context) =>
      Navigator.of(context).push(
        PageRouteBuilder<void>(
          opaque: false,
          pageBuilder: (_, _, _) => const ColoredBox(color: Colors.black),
        ),
      ),
  'a dialog': (context) => showDialog<void>(
    context: context,
    builder: (_) => const AlertDialog(content: Text('dialog')),
  ),
  'a standard bottom sheet': (context) => showModalBottomSheet<void>(
    context: context,
    builder: (_) => const SizedBox(height: 200),
  ),
};

void main() {
  for (final MapEntry(key: kind, value: push) in _kinds.entries) {
    testWidgets('$kind over the typing composer closes the keyboard, and '
        'closing it brings nothing back', (tester) async {
      final rig = await _rig(tester);
      await _type(tester, rig);

      unawaited(push(_navigator(tester).context));
      await tester.pumpAndSettle();
      expect(rig.set.composer.hasFocus, isFalse);

      _navigator(tester).pop();
      await tester.pumpAndSettle();
      _expectNothingBack(tester, rig);
    });
  }

  for (final name in [AttachSheet.routeName, ChatMessageMenu.routeName]) {
    testWidgets('the route $name finds the composer focused as it builds '
        '(its own keyboard rule reads it)', (tester) async {
      final rig = await _rig(tester);
      await _type(tester, rig);
      bool? focused;

      unawaited(
        _navigator(tester).push(
          PageRouteBuilder<void>(
            settings: RouteSettings(name: name),
            opaque: false,
            requestFocus: false,
            pageBuilder: (_, _, _) {
              focused ??= rig.set.composer.hasFocus;
              return const SizedBox.expand();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(focused, isTrue);
      _navigator(tester).pop();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('with the panel in the keyboard\'s place a sheet over it '
      'leaves the composer to the panel: still focused, still with no '
      'keyboard, the panel still up', (tester) async {
    final rig = await _rig(tester);
    rig.set.composer.requestFocus();
    await tester.pump();
    await rig.tapAction(tester, ChatComposerActions.panel);
    await rig.settle(tester);
    expect(rig.set.panelReplacesKeyboard, isTrue);

    unawaited(_kinds['a standard bottom sheet']!(_navigator(tester).context));
    await tester.pumpAndSettle();
    _navigator(tester).pop();
    await tester.pumpAndSettle();

    expect(rig.set.composer.hasFocus, isTrue);
    expect(rig.set.composer.softKeyboard.value, SoftKeyboardMode.suppressed);
    expect(rig.set.isPanelVisible, isTrue);
  });

  testWidgets('an edit after a surface closes asks for the keyboard on '
      'purpose', (tester) async {
    final rig = await _rig(tester);
    await _type(tester, rig);
    unawaited(_kinds['a dialog']!(_navigator(tester).context));
    await tester.pumpAndSettle();
    _navigator(tester).pop();
    await tester.pumpAndSettle();
    _expectNothingBack(tester, rig);

    rig.set.beginEdit(1, 'hello');
    await rig.settle(tester);

    expect(rig.set.composer.hasFocus, isTrue);
  });
}
