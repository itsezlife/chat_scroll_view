/// The demo's notes field, the one composer with lists on, beside the chat's,
/// which keeps them off.
///
/// **Seam:** the dialog over the app's scopes, and the chat's input set,
/// driven by typing into their fields.
library;

import 'dart:async';

import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/notes_dialog.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/input_harness.dart';
import '../../../support/test_dependencies.dart';

Future<Dependencies> _services(WidgetTester tester) async {
  final dependencies = (await tester.runAsync(createTestDependencies))!;
  addTearDown(dependencies.dispose);
  return dependencies;
}

Future<void> _type(WidgetTester tester, String text) async {
  tester.testTextInput.enterText(text);
  await tester.pump();
}

void main() {
  testWidgets('typing "- " makes a bullet item in the notes field', (
    tester,
  ) async {
    final dependencies = await _services(tester);
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    unawaited(showNotesDialog(context, clipboard: dependencies.clipboard));
    await tester.pumpAndSettle();
    expect(find.byType(ChromeBox), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expectChromeText(tester, within: find.byType(ChromeBox));
    final notes = tester.widget<ComposerView>(find.byType(ComposerView));
    notes.controller.requestFocus();
    await tester.pump();

    // One key at a time: the marker is a keystroke's shortcut, not a paste's.
    await _type(tester, '-');
    await _type(tester, '- ');
    await _type(tester, 'one');

    expect(notes.controller.richText.plain, 'one');
    expect(
      notes.controller.richText.entities.single.kind,
      isA<EntityKind$List>(),
    );
  });

  testWidgets('the chat composer keeps "- " as text', (tester) async {
    final rig = await InputRig.pump(
      tester,
      dependencies: await _services(tester),
    );

    await rig.typeInField(tester, '-');
    await rig.typeInField(tester, '- ');
    await rig.typeInField(tester, '- one');

    expect(rig.set.composer.richText, const RichText.plain('- one'));
  });
}
