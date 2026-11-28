/// The keyboard across the package's own surfaces: the confirm box and the
/// sheet's small menus close a raised keyboard as they open, and closing
/// them gives nothing back.
///
/// **Seam:** [ConfirmBox.show] and [AttachMenu.show] over a page whose field
/// has focus and a raised keyboard, on a navigator with no host observer;
/// observed through the field's focus and the test text input.
library;

import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

final class _Host {
  final focus = FocusNode(debugLabel: 'host field');
  late BuildContext context;

  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1200, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.light(),
          child: ChromeStringsScope(
            strings: ChromeStringsPresets.english,
            child: child!,
          ),
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              this.context = context;
              return Align(
                alignment: Alignment.bottomCenter,
                child: TextField(focusNode: focus),
              );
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

  void expectNothingBack(WidgetTester tester) {
    expect(focus.hasFocus, isFalse, reason: 'the field got focus back');
    expect(
      tester.testTextInput.isVisible,
      isFalse,
      reason: 'the keyboard came back',
    );
  }
}

void main() {
  testWidgets('the confirm box closes the keyboard, and a cancel gives '
      'nothing back', (tester) async {
    final host = _Host();
    await host.pump(tester);
    final box = ConfirmBoxController(
      policy: const AttachSheetPolicy.desktop(),
      selection: AttachSelection(
        policy: const AttachPolicy.desktop(),
        limits: const AttachLimits(),
      ),
      intake: FakeFileIntake(),
    );
    addTearDown(box.dispose);
    box.addFiles([
      const IntakeFile(
        source: IntakeSource.path('/p/a.jpg'),
        name: 'a.jpg',
        size: 900,
        mimeType: 'image/jpeg',
      ),
    ]);

    unawaited(ConfirmBox.show(host.context, controller: box));
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmBoxView), findsOneWidget);
    expect(host.focus.hasFocus, isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmBoxView), findsNothing);
    host.expectNothingBack(tester);
  });

  testWidgets('a menu of the sheet closes the keyboard, and a dismiss gives '
      'nothing back', (tester) async {
    final host = _Host();
    await host.pump(tester);

    unawaited(
      AttachMenu.show(
        host.context,
        anchor: const Rect.fromLTWH(1100, 1500, 44, 44),
        entries: [
          AttachMenuEntry(id: 'one', label: 'One', onSelected: (_) async {}),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('One'), findsOneWidget);
    expect(host.focus.hasFocus, isFalse);

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('One'), findsNothing);
    host.expectNothingBack(tester);
  });
}
