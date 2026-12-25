import 'package:chat_scroll_view_example/src/common/strings/demo_chrome_strings.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_prompt.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notification_prompt_gate.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_transfer/testing.dart';

void main() {
  late FakeTransferEnvelope envelope;
  late FakeKeyValueStore store;

  setUp(() {
    envelope = FakeTransferEnvelope();
    store = FakeKeyValueStore();
  });

  Widget app(NotificationPrompt? prompt) => MaterialApp(
    builder: (context, child) =>
        ChromeThemeScope(palette: const ChromePalette.dark(), child: child!),
    home: NotificationPromptGate(
      prompt: prompt,
      child: const Scaffold(body: Text('Chats')),
    ),
  );

  NotificationPrompt prompt() => NotificationPrompt(
    access: EnvelopeNotificationAccess(envelope),
    store: store,
    now: () => DateTime.utc(2026, 11, 29),
  );

  testWidgets('a refusal shows the explanation; "not now" waits', (
    tester,
  ) async {
    envelope
      ..access = TransferNotificationAccess.askable
      ..answerToRequest = TransferNotificationAccess.askable;

    await tester.pumpWidget(app(prompt()));
    await tester.pumpAndSettle();

    expect(envelope.prompts, 1, reason: 'the system asked once it showed');
    expect(find.text(DemoNotificationStrings.title), findsOneWidget);
    expect(find.text(DemoNotificationStrings.proceed), findsOneWidget);
    expectChromeText(tester, within: find.byType(ChromeAlert));

    await tester.tap(find.text(DemoNotificationStrings.later));
    await tester.pumpAndSettle();

    expect(find.byType(ChromeAlert), findsNothing);
    expect(envelope.prompts, 1);
    expect(
      await store.read(NotificationPrompt.namespace, 'schedule'),
      isNotNull,
    );
  });

  testWidgets('refused for good, the explanation opens the settings', (
    tester,
  ) async {
    envelope.access = TransferNotificationAccess.blocked;

    await tester.pumpWidget(app(prompt()));
    await tester.pumpAndSettle();
    await tester.tap(find.text(DemoNotificationStrings.settings));
    await tester.pumpAndSettle();

    expect(envelope.prompts, 0);
    expect(envelope.settingsOpened, 1);
  });

  testWidgets('granted, or no prompt, shows nothing', (tester) async {
    await tester.pumpWidget(app(prompt()));
    await tester.pumpAndSettle();
    expect(find.byType(ChromeAlert), findsNothing);

    await tester.pumpWidget(app(null));
    await tester.pumpAndSettle();
    expect(find.text('Chats'), findsOneWidget);
  });

  testWidgets('a rebuilt first screen asks nothing more', (tester) async {
    envelope
      ..access = TransferNotificationAccess.askable
      ..answerToRequest = TransferNotificationAccess.granted;
    final once = prompt();

    await tester.pumpWidget(app(once));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(once));
    await tester.pumpAndSettle();

    expect(envelope.prompts, 1);
  });
}
