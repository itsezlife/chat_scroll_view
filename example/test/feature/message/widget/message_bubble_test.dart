/// A message row on its own: a bubble, how its message is on its way, and
/// the look it is drawn with. No outbox, no container, no backend.
///
/// **Seam:** `MessageBubble` over a `MessageDelivery` and `MessageTokens`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/failed_badge.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/row_entrance.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromePalette, ChromeThemeScope;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/message_delivery_fake.dart';

void main() {
  late MessageDelivery$Fake delivery;
  setUp(() => delivery = MessageDelivery$Fake());
  tearDown(() => delivery.dispose());

  Future<void> pump(WidgetTester tester, {required bool own}) async {
    final selection = ChatSelectionController();
    addTearDown(selection.dispose);
    final at = DateTime(2026, 5, 29, 14, 15);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: child!,
        ),
        home: MessageTokensScope(
          tokens: MessageTokens.dark,
          child: Scaffold(
            body: RowEntranceScope(
              atBottom: () => true,
              builder: (context, _) => MessageBubble(
                message: ChatMessage$User(
                  id: 7,
                  sender: 'Ada',
                  createdAt: at,
                  updatedAt: at,
                  content: 'on my way',
                ),
                isOutgoing: own,
                selection: selection,
                delivery: delivery,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  DeliveryGlyph? shown(WidgetTester tester) =>
      tester.widget<MessageMeta>(find.byType(MessageMeta)).delivery;

  testWidgets('an own message shows its status, and the next one as soon as '
      'the delivery tells it', (tester) async {
    delivery.show(7, DeliveryGlyph.sending);
    await pump(tester, own: true);
    expect(shown(tester), DeliveryGlyph.sending);
    expect(find.byType(FailedBadge), findsNothing);

    delivery.show(7, DeliveryGlyph.notSent);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(shown(tester), DeliveryGlyph.notSent);
    expect(find.byType(FailedBadge), findsOneWidget);
    expect(delivery.entered, [7], reason: 'the entrance is asked once');
  });

  testWidgets('another\'s message shows no status and asks for none', (
    tester,
  ) async {
    delivery.show(7, DeliveryGlyph.sending);
    await pump(tester, own: false);
    expect(shown(tester), isNull);
    expect(delivery.entered, isEmpty);
  });
}
