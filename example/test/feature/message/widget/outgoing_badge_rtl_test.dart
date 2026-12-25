/// The time pill and the error badge mirror with the chrome: the badge
/// sits after the time in a left-to-right chat and before it in a
/// right-to-left one.
library;

import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/failed_badge.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/message_delivery_outbox.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_account.dart';
import '../../../support/test_outbox.dart';

void main() {
  const chat = ChatId('c1');

  Future<void> pumpFailed(WidgetTester tester, TextDirection direction) async {
    final server = ChatServer$Fake(
      seed: TestAccount.seed,
      peerDelay: Duration.zero,
    );
    final demo = TestOutbox.over(
      FakeOutboxTransfers(),
      server: server,
      latency: AccountMessages$Fake.defaultLatency,
    );
    addTearDown(demo.dispose);
    final source = GeneratedChatDataSource(messageCount: 0);
    final bound = demo.chat(chat);
    await bound.bind(source).restore();
    server.script(chat, ChatServerScript.reject);
    final message = bound.sendText('failed')!;
    // The server answers on a timer.
    await tester.pump(const Duration(milliseconds: 50));
    expect(bound.binding.isFailedAt(message.position), isTrue);
    final selection = ChatSelectionController();
    addTearDown(selection.dispose);

    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: MessageBubble(
                  isOutgoing: true,
                  message: source.getMessage(message.position)!,
                  selection: selection,
                  delivery: MessageDelivery$Outbox(bound),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  for (final direction in TextDirection.values) {
    testWidgets('the badge sits after the time in a ${direction.name} chat', (
      tester,
    ) async {
      await pumpFailed(tester, direction);

      final time = tester.getRect(find.byType(MessageMeta));
      final badge = tester.getRect(find.byType(FailedBadge));
      switch (direction) {
        case TextDirection.ltr:
          expect(badge.left, greaterThanOrEqualTo(time.right));
        case TextDirection.rtl:
          expect(badge.right, lessThanOrEqualTo(time.left));
      }
    });
  }
}
