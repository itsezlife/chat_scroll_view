/// The app's button and sheet row press as the chrome does, once per tap.
///
/// **Seam:** the pressed widgets.
library;

import 'package:chat_scroll_view_example/src/common/theme/app_theme.dart';
import 'package:chat_scroll_view_example/src/common/widget/app_sheet_row.dart';
import 'package:chat_scroll_view_example/src/common/widget/app_text_button.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (name, make) in <(String, Widget Function(VoidCallback onTap))>[
    (
      'the button in words',
      (onTap) => AppTextButton(label: 'Go', onPressed: onTap),
    ),
    (
      'the filled button',
      (onTap) => AppTextButton.filled(
        label: 'Go',
        icon: Icons.refresh,
        onPressed: onTap,
      ),
    ),
    (
      'the row of a sheet',
      (onTap) => AppSheetRow(icon: Icons.copy, label: 'Go', onTap: onTap),
    ),
  ]) {
    testWidgets('$name answers a press with the chrome ink, in the chrome '
        'text, and is a button to a screen reader', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        ChromeThemeScope(
          palette: AppTheme.palette,
          child: MaterialApp(
            theme: AppTheme.material(AppTheme.palette),
            // No Material above it: the words carry their own style.
            home: Center(child: make(() => taps++)),
          ),
        ),
      );
      expect(
        find.ancestor(of: find.text('Go'), matching: find.byType(ChromeInk)),
        findsOneWidget,
      );
      expectChromeText(tester);
      await tester.tap(find.text('Go'));
      expect(taps, 1);
      expect(
        tester.getSemantics(find.text('Go')),
        isSemantics(label: 'Go', isButton: true, hasTapAction: true),
      );
      await tester.pumpAndSettle();
    });
  }

  testWidgets('a button grows with its words', (tester) async {
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: AppTheme.palette,
        child: MaterialApp(
          theme: AppTheme.material(AppTheme.palette),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(3)),
            child: Center(
              child: AppTextButton(label: 'Go', onPressed: () {}),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(ChromePillButton)).height,
      greaterThanOrEqualTo(tester.getSize(find.text('Go')).height),
    );
  });
}
