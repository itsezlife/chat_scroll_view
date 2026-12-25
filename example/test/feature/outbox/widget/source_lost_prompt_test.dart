import 'package:chat_scroll_view_example/src/common/strings/demo_chrome_strings.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/widget/source_lost_prompt.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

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

    expect(find.text(DemoTransferStrings.sourceLostTitle), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      tester.widget<Text>(find.text(DemoTransferStrings.pickFile)).style!.color,
      const ChromePalette.dark().accent,
    );
    expectChromeText(tester, within: find.byType(ChromeAlert));
  });

  for (final (lost, title, message) in [
    (
      LostSource.edit,
      DemoTransferStrings.editLostTitle,
      DemoTransferStrings.editLostMessage,
    ),
    (
      LostSource.notAPhoto,
      DemoTransferStrings.notAPhotoTitle,
      DemoTransferStrings.notAPhotoMessage,
    ),
  ]) {
    testWidgets('${lost.name}: says that the edit is lost before a photo is '
        'picked, and offers photos only', (tester) async {
      await open(tester, lost: lost);
      expect(find.text(title), findsOneWidget);
      expect(find.text(message), findsOneWidget);
      expect(message, contains('без правок'));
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
    await tester.tap(find.text(DemoTransferStrings.cancel));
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
