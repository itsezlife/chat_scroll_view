import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_editor/mpx_editor.dart';

/// The form the media editor has on each platform, whatever opened it.
abstract final class EditorForms {
  /// Every platform the app runs on; a browser's look is held apart, no test
  /// runs in one.
  static final TargetPlatformVariant variant = TargetPlatformVariant({
    ...expected.keys,
  });

  /// In a window 390 wide, and in one 1200 wide.
  static const Map<TargetPlatform, (EditorForm, EditorForm)> expected = {
    TargetPlatform.android: (EditorForm.phone, EditorForm.column),
    TargetPlatform.iOS: (EditorForm.phone, EditorForm.column),
    TargetPlatform.macOS: (EditorForm.window, EditorForm.window),
    TargetPlatform.windows: (EditorForm.window, EditorForm.window),
    TargetPlatform.linux: (EditorForm.window, EditorForm.window),
  };

  /// Makes the window as wide as each class is and holds the form of the open
  /// editor, at rest, to the table.
  static Future<void> check(
    WidgetTester tester, {
    required Future<void> Function() rest,
  }) async {
    final (narrow, wide) = expected[defaultTargetPlatform]!;
    for (final (width, form) in [(390.0, narrow), (1200.0, wide)]) {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Size(width, 800);
      await rest();
      expect(_shown, form, reason: '$width');
      expect(tester.takeException(), isNull);
    }
  }

  static EditorForm? get _shown {
    final shown = {
      if (find.byType(EditorToolRow).evaluate().isNotEmpty) EditorForm.phone,
      if (find.byType(EditorColumnTools).evaluate().isNotEmpty)
        EditorForm.column,
      if (find.byType(EditorWindowPlate).evaluate().isNotEmpty)
        EditorForm.window,
    };
    return shown.length == 1 ? shown.single : null;
  }
}
