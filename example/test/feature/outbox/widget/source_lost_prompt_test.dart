import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/lost_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/widget/source_lost_prompt.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/test_l10n.dart';

void main() {
  late FakeFileIntake intake;
  Future<SourceBytes?>? asked;

  setUp(() => intake = FakeFileIntake());

  Future<void> open(
    WidgetTester tester, {
    LostSource lost = LostSource.file,
  }) async {
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => asked = SourceLostPrompt.ask(
                  context,
                  intake: intake,
                  lost: lost,
                ),
                child: const Text('retry'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('retry'));
    await tester.pumpAndSettle();
  }

  testWidgets('says why, in the chrome face', (tester) async {
    await open(tester);

    expect(find.text(TestL10n.en.sourceLostTitle), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      tester
          .widget<Text>(find.text(TestL10n.en.sourceLostPickFile))
          .style!
          .color,
      const ChromePalette.dark().accent,
    );
    expectChromeText(tester, within: find.byType(ChromeAlert));
  });

  for (final (lost, title, message) in [
    (LostSource.edit, TestL10n.en.editLostTitle, TestL10n.en.editLostMessage),
    (
      LostSource.notAPhoto,
      TestL10n.en.notAPhotoTitle,
      TestL10n.en.notAPhotoMessage,
    ),
  ]) {
    testWidgets('${lost.name}: says that the edit is lost before a photo is '
        'picked, and offers photos only', (tester) async {
      await open(tester, lost: lost);
      expect(find.text(title), findsOneWidget);
      expect(find.text(message), findsOneWidget);
      expect(message, contains('goes without'));
      expect(intake.pickRequests, isEmpty);

      await tester.tap(find.byKey(const ValueKey('chrome-alert-confirm')));
      await tester.pumpAndSettle();
      expect(intake.pickRequests.single.filter, IntakeFilter.images);
    });
  }

  testWidgets('the picked file is the new source', (tester) async {
    intake.enqueuePick([
      const IntakeFile(
        source: IntakeSource.path('/photos/again.jpg'),
        name: 'again.jpg',
        size: 42,
      ),
    ]);
    await open(tester);

    await tester.tap(find.byKey(const ValueKey('chrome-alert-confirm')));
    await tester.pumpAndSettle();
    final source = await asked;

    expect(source?.size, 42);
    expect(intake.pickRequests.single.multiple, isFalse);
  });

  testWidgets('a cancel, of the prompt or of the file dialog, gives none', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text(TestL10n.en.sourceLostCancel));
    await tester.pumpAndSettle();
    expect(await asked, isNull);
    expect(intake.pickRequests, isEmpty);

    await tester.tap(find.text('retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chrome-alert-confirm')));
    await tester.pumpAndSettle();
    expect(await asked, isNull);
  });
}
